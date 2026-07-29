import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:logger/logger.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:farm_gate_app/models/order.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _flutterLocalNotificationsPlugin =
      FlutterLocalNotificationsPlugin();
  final Logger _logger = Logger();
  final StreamController<String?> _notificationTapController =
      StreamController<String?>.broadcast();
  final Set<String> _seenOrderSignatures = <String>{};
  int _lastNotificationAtSec = 0;

  bool shouldShowNewOrderNotification(
    int newlyAdded,
    List<String> signatures, {
    int? nowSec,
  }) {
    if (newlyAdded <= 0 || signatures.isEmpty) return false;

    final currentTime = nowSec ?? DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final unseen = signatures.where((s) => !_seenOrderSignatures.contains(s)).toList();
    if (unseen.isEmpty) return false;

    // Avoid notification storms when the server sends a large backlog.
    if (newlyAdded >= 10 || unseen.length >= 10) {
      return false;
    }

    if (currentTime - _lastNotificationAtSec < 60) {
      return false;
    }

    return true;
  }

  Future<void> initialize() async {
    try {
      // load persisted seen signatures and last notification time
      try {
        final prefs = await SharedPreferences.getInstance();
        final seen = prefs.getStringList('seen_order_signatures') ?? <String>[];
        _seenOrderSignatures.addAll(seen);
        _lastNotificationAtSec = prefs.getInt('last_notification_at') ?? 0;
      } catch (_) {
        // non-fatal
      }
      // Android settings
      const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
      
      // iOS settings
      const iosSettings = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );
      
      const initializationSettings = InitializationSettings(
        android: androidSettings,
        iOS: iosSettings,
      );

      await _flutterLocalNotificationsPlugin.initialize(
        settings: initializationSettings,
        onDidReceiveNotificationResponse: _onNotificationTap,
      );

      // Create notification channel with sound for Android 8.0+
      await _createNotificationChannels();

      _logger.i('Notification service initialized');
    } catch (e) {
      _logger.e('Error initializing notifications: $e');
    }
  }

  Future<void> _createNotificationChannels() async {
    try {
      final androidPlugin = _flutterLocalNotificationsPlugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      
      if (androidPlugin != null) {
        const incomingOrderChannel = AndroidNotificationChannel(
          'farm_gate_incoming_orders',
          'Incoming Order Alerts',
          description: 'High priority alerts for incoming orders with sound',
          importance: Importance.max,
          enableLights: true,
          enableVibration: true,
          playSound: true,
          showBadge: true,
        );

        await androidPlugin.createNotificationChannel(incomingOrderChannel);
        _logger.i('Notification channels created');

        if (Platform.isAndroid) {
          try {
            await androidPlugin.requestFullScreenIntentPermission();
          } catch (_) {
            _logger.w('Full-screen intent permission request failed or is unavailable');
          }
        }
      }
    } catch (e) {
      _logger.e('Error creating notification channels: $e');
    }
  }

  void _onNotificationTap(NotificationResponse response) {
    _logger.i('Notification tapped: ${response.payload}');
    _notificationTapController.add(response.payload);
  }

  Stream<String?> get onNotificationTap => _notificationTapController.stream;

  void dispatchNotificationPayload(String? payload) {
    if (payload != null) {
      _notificationTapController.add(payload);
    }
  }

  Future<String?> getInitialNotificationPayload() async {
    try {
      final details =
          await _flutterLocalNotificationsPlugin.getNotificationAppLaunchDetails();
      if (details?.didNotificationLaunchApp ?? false) {
        return details?.notificationResponse?.payload;
      }
    } catch (e) {
      _logger.w('Failed to get launch payload: $e');
    }
    return null;
  }

  Future<void> showNotification({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {
    try {
      const androidDetails = AndroidNotificationDetails(
        'farm_gate_incoming_orders',
        'Farm Gate Alerts',
        channelDescription: 'Urgent farm gate alerts and order notifications',
        importance: Importance.max,
        priority: Priority.max,
        showWhen: true,
        enableVibration: true,
        playSound: true,
        fullScreenIntent: true,
        ticker: 'Farm Gate Alert',
        category: AndroidNotificationCategory.call,
        visibility: NotificationVisibility.public,
        autoCancel: false,
        ongoing: true,
      );

      const iosDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );

      const notificationDetails = NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      );

      await _flutterLocalNotificationsPlugin.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: notificationDetails,
        payload: payload,
      );

      _logger.d('Notification shown: $title');
    } catch (e) {
      _logger.e('Error showing notification: $e');
    }
  }

  /// Show a summary notification for newly arrived orders only if at least
  /// one of the provided signatures hasn't been seen before and notifications
  /// are not being sent too frequently.
  String _formatOrderBody(String? productType, double? quantity) {
    final cleanedProductType = (productType ?? '').trim();
    final validQuantity = quantity != null && quantity.isFinite && quantity > 0;

    if (cleanedProductType.isNotEmpty && validQuantity) {
      final formattedQuantity = quantity % 1 == 0 ? quantity.toInt().toString() : quantity.toString();
      return '$formattedQuantity kg of $cleanedProductType is needed';
    }

    if (cleanedProductType.isNotEmpty) {
      return 'New order for $cleanedProductType is available';
    }

    if (validQuantity) {
      final formattedQuantity = quantity % 1 == 0 ? quantity.toInt().toString() : quantity.toString();
      return '$formattedQuantity kg is needed';
    }

    return 'A new order is available';
  }

  Future<void> showNewOrdersIfNotSeen(
    int newlyAdded,
    List<String> signatures, {
    String? productType,
    double? quantity,
  }) async {
    try {
      if (newlyAdded <= 0 || signatures.isEmpty) return;

      final nowSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      final unseen = signatures.where((s) => !_seenOrderSignatures.contains(s)).toList();

      if (!shouldShowNewOrderNotification(newlyAdded, signatures, nowSec: nowSec)) {
        if (unseen.isNotEmpty) {
          _logger.d('Skipping notification for batch newlyAdded=$newlyAdded unseen=${unseen.length}');
        }
        return;
      }

      // Persist seen signatures and timestamp
      _seenOrderSignatures.addAll(unseen);
      // Keep the seen signatures bounded to avoid unbounded memory growth
      const maxSeen = 500;
      if (_seenOrderSignatures.length > maxSeen) {
        final keep = _seenOrderSignatures.toList().sublist(_seenOrderSignatures.length - maxSeen);
        _seenOrderSignatures.clear();
        _seenOrderSignatures.addAll(keep);
      }

      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setStringList('seen_order_signatures', _seenOrderSignatures.toList());
        await prefs.setInt('last_notification_at', nowSec);
      } catch (e) {
        _logger.w('Failed to persist seen signatures: $e');
      }

      _lastNotificationAtSec = nowSec;

      _logger.i('Showing notification: newlyAdded=$newlyAdded unseen=${unseen.length} sample=${unseen.take(3).toList()}');

      final String body = _formatOrderBody(productType, quantity);

      await showNotification(
        id: nowSec,
        title: '📢 New order available',
        body: body,
        payload: 'new_orders',
      );
    } catch (e) {
      _logger.e('Error in showNewOrdersIfNotSeen: $e');
    }
  }

  Future<void> showOrderNotification(Order order) async {
    final String body = _formatOrderBody(order.productType, order.totalNeeded);
    final payload = jsonEncode({
      'type': 'order',
      'arrivedAt': DateTime.now().toIso8601String(),
      'order': order.toJson(),
    });

    const androidDetails = AndroidNotificationDetails(
      'farm_gate_incoming_orders',
      'Incoming Order Alerts',
      channelDescription: 'Urgent incoming order alerts',
      importance: Importance.max,
      priority: Priority.max,
      showWhen: true,
      enableVibration: true,
      playSound: true,
      fullScreenIntent: true,
      ticker: 'Incoming Order',
      category: AndroidNotificationCategory.call,
      visibility: NotificationVisibility.public,
      autoCancel: false,
      ongoing: true,
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
      sound: 'default',
      threadIdentifier: 'incoming_order',
    );

    const notificationDetails = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _flutterLocalNotificationsPlugin.show(
      id: DateTime.now().millisecondsSinceEpoch ~/ 1000,
      title: '📦 New Order Available',
      body: body,
      notificationDetails: notificationDetails,
      payload: payload,
    );
  }

  Future<void> showCommitmentNotification(String status, String productType) async {
    String title;
    String body;

    if (status == 'APPROVED') {
      title = '✅ Commitment Approved';
      body = 'Your commitment for $productType has been approved. You can proceed with delivery.';
    } else if (status == 'REJECTED') {
      title = '❌ Commitment Rejected';
      body = 'Your commitment for $productType was rejected.';
    } else {
      title = '📋 Commitment Pending';
      body = 'Your commitment for $productType is still waiting for admin approval.';
    }

    await showNotification(
      id: DateTime.now().millisecondsSinceEpoch ~/ 1000,
      title: title,
      body: body,
      payload: 'commitment_${DateTime.now().millisecondsSinceEpoch}',
    );
  }

  Future<void> showSyncCompleteNotification(int count) async {
    await showNotification(
      id: DateTime.now().millisecondsSinceEpoch ~/ 1000,
      title: '🔄 Sync Complete',
      body: '$count items synced successfully',
      payload: 'sync_complete',
    );
  }

  /// Show notification with enhanced sound for incoming orders
  Future<void> showNotificationWithSound({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {
    try {
      const androidDetails = AndroidNotificationDetails(
        'farm_gate_incoming_orders',
        'Incoming Order Alerts',
        channelDescription: 'High priority alerts for incoming orders',
        importance: Importance.max,
        priority: Priority.max,
        showWhen: true,
        enableVibration: true,
        playSound: true,
        fullScreenIntent: true,
        ticker: 'Incoming Order',
        category: AndroidNotificationCategory.alarm,
        visibility: NotificationVisibility.public,
        autoCancel: false,
        ongoing: true,
      );

      const iosDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
        sound: 'default',
        threadIdentifier: 'incoming_order',
      );

      const notificationDetails = NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      );

      await _flutterLocalNotificationsPlugin.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: notificationDetails,
        payload: payload,
      );

      _logger.d('Notification with sound shown: $title');
    } catch (e) {
      _logger.e('Error showing notification with sound: $e');
    }
  }

  Future<void> cancelAllNotifications() async {
    await _flutterLocalNotificationsPlugin.cancelAll();
    _logger.d('All notifications cancelled');
  }
}