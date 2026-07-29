import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:vibration/vibration.dart';
import 'package:farm_gate_app/models/order.dart';
import 'package:farm_gate_app/models/call_history.dart';
import 'package:farm_gate_app/repositories/call_history_repository.dart';
import 'package:farm_gate_app/repositories/commitment_repository.dart';
import 'package:farm_gate_app/providers/incoming_order_provider.dart';
import 'package:farm_gate_app/providers/providers.dart';
import 'package:farm_gate_app/services/notification_service.dart';

class OrderCallScreen extends ConsumerStatefulWidget {
  final Order order;
  final VoidCallback onAccepted;
  final VoidCallback onRejected;

  static bool shouldRecordCallHistory(String status) {
    return status == 'ACCEPTED';
  }

  const OrderCallScreen({
    super.key,
    required this.order,
    required this.onAccepted,
    required this.onRejected,
  });

  @override
  ConsumerState<OrderCallScreen> createState() => _OrderCallScreenState();
}

class _OrderCallScreenState extends ConsumerState<OrderCallScreen>
    with TickerProviderStateMixin {
  late AnimationController _scaleController;
  late AnimationController _pulseController;
  late Animation<double> _scaleAnimation;
  late Animation<double> _pulseAnimation;
  final AudioPlayer _audioPlayer = AudioPlayer();
  bool _isProcessing = false;
  bool _isAlerting = false;
  
  // Timeout tracking
  late int _timeoutSeconds;
  int _secondsRemaining = 0;
  Timer? _countdownTimer;
  DateTime? _callStartedAt;

  @override
  void initState() {
    super.initState();
    _initializeAnimations();
    _playCallAlert();
  }

  void _initializeAnimations() {
    // Scale animation for entry
    _scaleController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );
    _scaleAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _scaleController, curve: Curves.elasticOut),
    );

    // Pulse animation for the ring effect
    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    )..repeat();
    _pulseAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _scaleController.forward();
  }

  Future<void> _playCallAlert() async {
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      _isAlerting = true;

      try {
        // Get farmer preferences for alerts
        final farmerId = ref.read(currentFarmerIdProvider);
        if (farmerId == null) {
          if (mounted) {
            setState(() {
              _timeoutSeconds = 60;
              _secondsRemaining = 60;
            });
            _startCallTimeout();
          }
          return;
        }

        final prefsRepo = FarmerPreferencesRepository();
        final prefs = await prefsRepo.getPreferences(farmerId);

        // Play sound if enabled
        if (prefs.enableSoundAlerts) {
          try {
            await _audioPlayer.setReleaseMode(ReleaseMode.loop);
            await _audioPlayer.play(
              AssetSource('sounds/ringtone.wav'),
              volume: 1.0,
            );
          } catch (_) {
            // fallback to system notification sound when asset playback fails
            try {
              await NotificationService().showNotificationWithSound(
                id: DateTime.now().millisecondsSinceEpoch ~/ 1000,
                title: 'Order Incoming!',
                body: '${widget.order.productType} - ${widget.order.remainingQuantity.toStringAsFixed(1)} KG',
              );
            } catch (_) {}
          }
        }

        // Vibrate if enabled
        if (prefs.enableVibrationAlerts) {
          try {
            final hasVibrator = await Vibration.hasVibrator();
            if (hasVibrator) {
              await Vibration.vibrate(
                pattern: [0, 500, 200, 500],
                repeat: 0,
              );
            }
          } catch (_) {
            try {
              await HapticFeedback.heavyImpact();
            } catch (_) {}
          }
        }

        // Check for auto-accept
        if (prefs.shouldAutoAccept(widget.order.productType)) {
          await Future.delayed(const Duration(milliseconds: 500));
          if (mounted) {
            await _handleAcceptOrder();
          }
        }

        // Set timeout from preferences
        if (mounted) {
          setState(() {
            _timeoutSeconds = prefs.callTimeoutSeconds;
            _secondsRemaining = _timeoutSeconds;
          });
          _startCallTimeout();
        }
      } catch (_) {
        // Continue with default settings
        if (mounted) {
          setState(() {
            _timeoutSeconds = 60;
            _secondsRemaining = 60;
          });
          _startCallTimeout();
        }
      }
    });
  }

  void _startCallTimeout() {
    _callStartedAt = DateTime.now();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;

      setState(() {
        _secondsRemaining--;
      });

      // Auto-reject when timeout reached
      if (_secondsRemaining <= 0) {
        _handleTimeoutReject();
      }
    });
  }

  Future<void> _handleTimeoutReject() async {
    _countdownTimer?.cancel();
    await _stopCallAlert();
    await _cleanupRejectedOrder();

    if (!mounted) return;
    final navigator = Navigator.of(context);

    HapticFeedback.lightImpact();
    ref.read(incomingOrderProvider.notifier).dismissCall();
    widget.onRejected();
    navigator.pop();
  }

  Future<void> _cleanupRejectedOrder() async {
    try {
      final repo = CommitmentRepository();
      Order? localOrder;
      if (widget.order.id != null) {
        localOrder = await repo.getOrderById(widget.order.id!);
      }
      if (localOrder == null && widget.order.serverId != null) {
        localOrder = await repo.getOrderByServerId(widget.order.serverId!);
      }

      if (localOrder == null) return;
      final commitments = await repo.getCommitmentsByOrderId(localOrder.id!);
      if (commitments.isEmpty) {
        await repo.deleteOrder(localOrder.id!);
      }
    } catch (_) {
      // ignore cleanup failures
    }
  }

  Future<void> _recordCallHistory(String status) async {
    if (!OrderCallScreen.shouldRecordCallHistory(status)) return;

    try {
      final farmerId = ref.read(currentFarmerIdProvider);
      if (farmerId == null) return;

      final respondedAt = DateTime.now();
      final responseTime = _callStartedAt != null 
          ? respondedAt.difference(_callStartedAt!).inSeconds 
          : null;

      final history = CallHistory(
        farmerId: farmerId,
        orderId: widget.order.id ?? 0,
        orderServerId: widget.order.serverId,
        productType: widget.order.productType,
        quantity: widget.order.remainingQuantity,
        status: status,
        receivedAt: _callStartedAt ?? DateTime.now(),
        respondedAt: status != 'MISSED' ? respondedAt : null,
        responseTimeSeconds: status != 'MISSED' ? responseTime : null,
      );

      final repo = CallHistoryRepository();
      await repo.insertCallHistory(history);
    } catch (_) {
      // Silently fail if recording doesn't work
    }
  }

  @override
  void dispose() {
    _stopCallAlert();
    _countdownTimer?.cancel();
    _scaleController.dispose();
    _pulseController.dispose();
    _audioPlayer.dispose();
    super.dispose();
  }

  Future<void> _stopCallAlert() async {
    if (!_isAlerting) return;
    _isAlerting = false;

    try {
      await _audioPlayer.stop();
    } catch (_) {}

    try {
      await Vibration.cancel();
    } catch (_) {}
  }

  Future<void> _handleAcceptOrder() async {
    if (_isProcessing) return;
    
    if (!mounted) return;

    await _stopCallAlert();
    _countdownTimer?.cancel();
    setState(() => _isProcessing = true);
    
    try {
      await _recordCallHistory('ACCEPTED');

      if (mounted) {
        HapticFeedback.mediumImpact();
        ref.read(incomingOrderProvider.notifier).dismissCall();
        widget.onAccepted();
      }
    } catch (e) {
      if (mounted) debugPrint('Error selecting incoming order: $e');
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  Future<void> _handleRejectOrder() async {
    await _stopCallAlert();
    _countdownTimer?.cancel();
    await _cleanupRejectedOrder();
    HapticFeedback.lightImpact();
    ref.read(incomingOrderProvider.notifier).dismissCall();
    widget.onRejected();
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    final remaining = order.remainingQuantity;
    final deadline = order.deadline;
    
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: Colors.black.withValues(alpha: 0.7),
        body: Center(
          child: ScaleTransition(
            scale: _scaleAnimation,
            child: Container(
              margin: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(28),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.3),
                    blurRadius: 20,
                    spreadRadius: 5,
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Pulse ring animation at top
                  SizedBox(
                    height: 140,
                    child: Center(
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          // Outer pulse ring
                          ScaleTransition(
                            scale: _pulseAnimation,
                            child: Container(
                              width: 100,
                              height: 100,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.green.withValues(
                                    alpha: 0.5 * (1 - _pulseAnimation.value),
                                  ),
                                  width: 3,
                                ),
                              ),
                            ),
                          ),
                          // Inner ring
                          Container(
                            width: 80,
                            height: 80,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.green.shade200,
                                width: 2,
                              ),
                            ),
                          ),
                          // Center icon
                          Container(
                            width: 60,
                            height: 60,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.green,
                            ),
                            child: const Icon(
                              Icons.shopping_bag,
                              color: Colors.white,
                              size: 32,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  
                  // Countdown timer
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.timer,
                          color: _secondsRemaining <= 10 ? Colors.red : Colors.orange,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${_secondsRemaining.toString().padLeft(2, '0')}s',
                          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: _secondsRemaining <= 10 ? Colors.red : Colors.orange,
                          ),
                        ),
                      ],
                    ),
                  ),
                  
                  // Order details
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      children: [
                        Text(
                          'New Order Available!',
                          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        
                        // Product type
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.green.shade50,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.local_florist,
                                color: Colors.green.shade700,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Product Type',
                                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                        color: Colors.grey.shade600,
                                      ),
                                    ),
                                    Text(
                                      order.productType,
                                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        
                        // Quantity needed
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.blue.shade50,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.scale,
                                color: Colors.blue.shade700,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Remaining Quantity',
                                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                        color: Colors.grey.shade600,
                                      ),
                                    ),
                                    Text(
                                      '${remaining.toStringAsFixed(2)} KG',
                                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                        fontWeight: FontWeight.bold,
                                        color: Colors.blue.shade700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        
                        // Deadline if available
                        if (deadline != null) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.orange.shade50,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.calendar_today,
                                  color: Colors.orange.shade700,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Deadline',
                                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                          color: Colors.grey.shade600,
                                        ),
                                      ),
                                      Text(
                                        deadline,
                                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 28),
                      ],
                    ),
                  ),
                  
                  // Action buttons
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                    child: Row(
                      children: [
                        // Reject button
                        Expanded(
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: _isProcessing ? null : _handleRejectOrder,
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                decoration: BoxDecoration(
                                  color: Colors.red.shade50,
                                  border: Border.all(color: Colors.red.shade300),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  Icons.close,
                                  color: Colors.red.shade700,
                                  size: 28,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        // Accept button
                        Expanded(
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: _isProcessing ? null : _handleAcceptOrder,
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [Colors.green.shade400, Colors.green.shade700],
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: _isProcessing
                                    ? SizedBox(
                                        height: 28,
                                        width: 28,
                                        child: CircularProgressIndicator(
                                          valueColor: AlwaysStoppedAnimation(Colors.white),
                                        ),
                                      )
                                    : Icon(
                                        Icons.check,
                                        color: Colors.white,
                                        size: 28,
                                      ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
