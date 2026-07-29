import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:farm_gate_app/models/order.dart';
import 'package:farm_gate_app/services/notification_service.dart';
import 'package:farm_gate_app/views/screens/home_screen.dart';
import 'package:farm_gate_app/views/screens/product_upload_screen.dart';
import 'package:farm_gate_app/views/screens/commitment_screen.dart';
import 'package:farm_gate_app/views/screens/settings_screen.dart';
import 'package:farm_gate_app/views/screens/order_call_screen.dart';
import 'package:farm_gate_app/views/screens/order_feed_screen.dart';
import 'package:farm_gate_app/views/widgets/app_navigation_bar.dart';
import 'package:farm_gate_app/providers/incoming_order_provider.dart';

class AppShell extends ConsumerStatefulWidget {
  final int initialIndex;
  const AppShell({super.key, this.initialIndex = 0});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  late int _index;
  bool _isShowingOrderCall = false;
  StreamSubscription<String?>? _notificationTapSubscription;

  final List<Widget> _pages = const [
    HomeScreen(),
    ProductUploadScreen(),
    CommitmentScreen(),
    SettingsScreen(),
  ];

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex.clamp(0, _pages.length - 1);
    _listenForNotificationTaps();
    _processLaunchPayload();
  }

  Future<void> _listenForNotificationTaps() async {
    _notificationTapSubscription = NotificationService().onNotificationTap.listen((payload) {
      if (payload != null && mounted) {
        _handleNotificationPayload(payload);
      }
    });
  }

  Future<void> _processLaunchPayload() async {
    final payload = await NotificationService().getInitialNotificationPayload();
    if (payload != null && mounted) {
      _handleNotificationPayload(payload);
    }
  }

  void _handleNotificationPayload(String payload) {
    try {
      final parsed = jsonDecode(payload) as Map<String, dynamic>;
      if (parsed['type'] == 'order' && parsed['order'] is Map<String, dynamic>) {
        final arrivedAtString = parsed['arrivedAt'] as String?;
        if (arrivedAtString != null) {
          try {
            final arrivedAt = DateTime.parse(arrivedAtString);
            if (DateTime.now().difference(arrivedAt) > const Duration(seconds: 60)) {
              return;
            }
          } catch (_) {
            // ignore parse errors and continue
          }
        }

        final order = Order.fromJson(parsed['order'] as Map<String, dynamic>);
        ref.read(incomingOrderProvider.notifier).showIncomingOrder(order);
        if (!mounted) return;
        setState(() {
          _index = 0;
        });
      }
    } catch (_) {
      // ignore malformed notification payloads
    }
  }

  void _onTap(int idx) {
    setState(() => _index = idx);
  }

  @override
  void dispose() {
    _notificationTapSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final incomingOrder = ref.watch(incomingOrderProvider);

    ref.listen<IncomingOrderState>(incomingOrderProvider, (previous, next) {
      if (next.isVisible && next.order != null && mounted && !_isShowingOrderCall) {
        _isShowingOrderCall = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _showOrderCall(next.order!);
          } else {
            _isShowingOrderCall = false;
          }
        });
      }
    });

    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: _pages,
      ),
      bottomNavigationBar: AppNavigationBar(currentIndex: _index, onTap: _onTap),
      floatingActionButton: incomingOrder.isVisible && incomingOrder.order != null
          ? null
          : null,
    );
  }

  void _showOrderCall(dynamic order) {
    showGeneralDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 400),
      pageBuilder: (context, animation, secondaryAnimation) {
        return OrderCallScreen(
          order: order,
          onAccepted: () {
            _isShowingOrderCall = false;
            Navigator.of(context).pop();
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => OrderFeedScreen(orderToCommit: order),
              ),
            );
          },
          onRejected: () {
            _isShowingOrderCall = false;
            Navigator.of(context).pop();
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('✗ Order rejected'),
                backgroundColor: Colors.red,
              ),
            );
          },
        );
      },
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        return FadeTransition(opacity: animation, child: child);
      },
    );
  }
}
