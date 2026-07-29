import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:farm_gate_app/services/notification_service.dart';

class NotificationTestScreen extends StatefulWidget {
	const NotificationTestScreen({super.key});

	@override
	State<NotificationTestScreen> createState() => _NotificationTestScreenState();
}

class _NotificationTestScreenState extends State<NotificationTestScreen> {
	bool _sent = false;

	@override
	void initState() {
		super.initState();
		WidgetsBinding.instance.addPostFrameCallback((_) => _sendTestNotification());
	}

	Future<void> _sendTestNotification() async {
		try {
			try {
				await HapticFeedback.heavyImpact();
			} catch (_) {}

			await NotificationService().showNotificationWithSound(
				id: 999999,
				title: 'Test Incoming Order',
				body: 'This is a test alert from the app',
				payload: 'test_notification',
			);

			setState(() {
				_sent = true;
			});
		} catch (e) {
			// logged by NotificationService
		}
	}

	@override
	Widget build(BuildContext context) {
		return Scaffold(
			appBar: AppBar(title: const Text('Notification Test')),
			body: Padding(
				padding: const EdgeInsets.all(16.0),
				child: Column(
					crossAxisAlignment: CrossAxisAlignment.stretch,
					children: [
						const Text('This screen triggers a notification on open. Use it to verify sound and vibration.'),
						const SizedBox(height: 24),
						ElevatedButton(
							onPressed: _sendTestNotification,
							child: const Text('Send Test Notification'),
						),
						const SizedBox(height: 12),
						Text(_sent ? 'Last test sent.' : 'No test sent yet.'),
						const SizedBox(height: 24),
						const Text('Notes:'),
						const Text('- Run this on a real device and allow notifications.'),
						const Text('- If sound is silent, check Do Not Disturb and app permissions.'),
					],
				),
			),
		);
	}
}
