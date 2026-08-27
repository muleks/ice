import 'dart:convert';
import 'dart:io';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:farm_gate_app/database/database_helper.dart';
import 'package:farm_gate_app/models/order.dart';
import 'package:farm_gate_app/providers/providers.dart';
import 'package:farm_gate_app/repositories/farmer_repository.dart';
import 'package:farm_gate_app/services/remote_server_service.dart';
import 'package:farm_gate_app/utils/sample_data.dart';
// Shell imports screens internally; avoid direct imports here.
import 'package:farm_gate_app/views/screens/login_screen.dart';
// '/orders' and '/settings' routes now map to AppShell with indices.
import 'package:farm_gate_app/views/screens/product_upload_screen.dart';
import 'package:farm_gate_app/views/screens/notification_test_screen.dart';
import 'package:farm_gate_app/views/widgets/app_shell.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:farm_gate_app/services/location_permission_service.dart';
import 'package:farm_gate_app/services/notification_service.dart';
import 'package:farm_gate_app/services/server_monitor_service.dart';

/// Top-level background message handler required by `firebase_messaging`.
/// This runs in a separate background isolate when messages arrive while the
/// app is in the background or terminated (platform behavior varies).
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp();
  } catch (_) {}

  try {
    await NotificationService().initialize();
  } catch (_) {}

  final title = message.notification?.title ?? message.data['title'] ?? 'Farm Gate';
  final body = message.notification?.body ?? message.data['body'] ?? '';
  String? payload;

  try {
    final data = message.data;
    if (data.containsKey('type') && data['type'] == 'order') {
      payload = jsonEncode({
        'type': 'order',
        'order': data['order'] is String
            ? jsonDecode(data['order'] as String)
            : data['order'],
      });
    } else {
      payload = data['payload'] as String?;
    }
  } catch (_) {
    payload = message.data['payload'] as String?;
  }

  try {
    if (payload != null) {
      final parsed = jsonDecode(payload) as Map<String, dynamic>;
      if (parsed['type'] == 'order' && parsed['order'] is Map<String, dynamic>) {
        final order = Order.fromJson(parsed['order'] as Map<String, dynamic>);
        await NotificationService().showOrderNotification(order);
        NotificationService().dispatchNotificationPayload(payload);
      } else {
        await NotificationService().showNotificationWithSound(
          id: DateTime.now().millisecondsSinceEpoch ~/ 1000,
          title: title,
          body: body,
          payload: payload,
        );
      }
    } else {
      await NotificationService().showNotificationWithSound(
        id: DateTime.now().millisecondsSinceEpoch ~/ 1000,
        title: title,
        body: body,
        payload: payload,
      );
    }
  } catch (_) {}
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase and register background message handler so the
  // app can receive push notifications even when terminated.
  await Firebase.initializeApp();

  await FirebaseMessaging.instance.setForegroundNotificationPresentationOptions(
    alert: true,
    badge: true,
    sound: true,
  );

  final settings = await FirebaseMessaging.instance.requestPermission(
    alert: true,
    badge: true,
    sound: true,
  );
  // ignore: avoid_print
  print('FCM notification permissions: ${settings.authorizationStatus}');

  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }

  await DatabaseHelper().database;
  await NotificationService().initialize();
  // Foreground message handler: show a local notification when app is running.
  FirebaseMessaging.onMessage.listen((RemoteMessage message) async {
    final title = message.notification?.title ?? message.data['title'] ?? 'Farm Gate';
    final body = message.notification?.body ?? message.data['body'] ?? '';
    String? payload;

    try {
      final data = message.data;
      if (data.containsKey('type') && data['type'] == 'order') {
        payload = jsonEncode({
          'type': 'order',
          'order': data['order'] is String
              ? jsonDecode(data['order'] as String)
              : data['order'],
        });
      } else {
        payload = data['payload'] as String?;
      }
    } catch (_) {
      payload = message.data['payload'] as String?;
    }

    try {
      if (payload != null) {
        final parsed = jsonDecode(payload) as Map<String, dynamic>;
        if (parsed['type'] == 'order' && parsed['order'] is Map<String, dynamic>) {
          final order = Order.fromJson(parsed['order'] as Map<String, dynamic>);
          await NotificationService().showOrderNotification(order);
          return;
        }
      }

      await NotificationService().showNotificationWithSound(
        id: DateTime.now().millisecondsSinceEpoch ~/ 1000,
        title: title,
        body: body,
        payload: payload,
      );
    } catch (_) {}
  });

  FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) async {
    final payload = _extractPayload(message);
    NotificationService().dispatchNotificationPayload(payload);
  });

  final initialMessage = await FirebaseMessaging.instance.getInitialMessage();
  if (initialMessage != null) {
    final payload = _extractPayload(initialMessage);
    NotificationService().dispatchNotificationPayload(payload);
  }

  FirebaseMessaging.instance.onTokenRefresh.listen((String newToken) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedFarmerId = prefs.getInt('current_farmer_id');
      if (savedFarmerId != null) {
        final farmer = await FarmerRepository().getFarmerById(savedFarmerId);
        if (farmer != null && farmer.serverId != null && await RemoteServerService().isAvailable()) {
          await RemoteServerService().registerFcmToken(farmer.serverId!, newToken);
        }
      }
    } catch (_) {}
  });

  final prefs = await SharedPreferences.getInstance();
  final savedFarmerId = prefs.getInt('current_farmer_id');

  // Debug: Print what we're loading from preferences
  // ignore: avoid_print
  print('🌾 App startup - savedFarmerId from SharedPreferences: $savedFarmerId');

  // Print FCM token for testing (copy this to Firebase console send target)
  try {
    final token = await FirebaseMessaging.instance.getToken();
    if (token != null) {
      // ignore: avoid_print
      print('FCM token: $token');
      if (savedFarmerId != null) {
        final farmer = await FarmerRepository().getFarmerById(savedFarmerId);
        if (farmer != null && farmer.serverId != null && await RemoteServerService().isAvailable()) {
          await RemoteServerService().registerFcmToken(farmer.serverId!, token);
        }
      }
    }
  } catch (_) {}
  await SampleData.loadSampleOrders();

  runApp(
    ProviderScope(
      child: MyApp(initialRoute: savedFarmerId != null ? '/' : '/login', initialFarmerId: savedFarmerId),
    ),
  );
}

String? _extractPayload(RemoteMessage message) {
  try {
    final data = message.data;
    if (data.containsKey('type') && data['type'] == 'order') {
      return jsonEncode({
        'type': 'order',
        'order': data['order'] is String
            ? jsonDecode(data['order'] as String)
            : data['order'],
      });
    }
    return data['payload'] as String?;
  } catch (_) {
    return message.data['payload'] as String?;
  }
}

class MyApp extends ConsumerWidget {
  final String initialRoute;
  final int? initialFarmerId;

  const MyApp({
    super.key,
    required this.initialRoute,
    this.initialFarmerId,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Initialize farmer ID from SharedPreferences on app startup
    if (initialFarmerId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref.read(currentFarmerIdProvider.notifier).state = initialFarmerId;
        // ignore: avoid_print
        print('🌾 MyApp initialized currentFarmerIdProvider with: $initialFarmerId');
      });
    }

    // Run startup tasks once after first frame: ask for location permission
    // and start server availability monitoring so UI flags reflect server
    // online/offline state.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ensureLocationPermission(context);
      startServerMonitor(context);
    });
    return MaterialApp(
      title: 'Farm_gate_app',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.green,
        ),
        useMaterial3: true,
      ),
      initialRoute: initialRoute,
      routes: {
        '/': (context) => const AppShell(),
           '/orders': (context) => const AppShell(initialIndex: 0),
        '/commitments': (context) => const AppShell(initialIndex: 2),
        '/settings': (context) => const AppShell(initialIndex: 3),
        '/upload': (context) => const DeliveriesScreen(),
        '/login': (context) => const LoginScreen(),
        '/debug-notification-test': (context) => const NotificationTestScreen(),
      },
    );
  }
}
