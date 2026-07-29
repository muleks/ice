import 'package:flutter_test/flutter_test.dart';
import 'package:farm_gate_app/services/notification_service.dart';

void main() {
  group('NotificationService', () {
    test('suppresses large batches to avoid notification spam', () {
      final service = NotificationService();

      expect(
        service.shouldShowNewOrderNotification(
          12,
          ['server:order-1', 'server:order-2'],
          nowSec: 1000,
        ),
        isFalse,
      );
    });

    test('allows small batches when the cooldown window has passed', () {
      final service = NotificationService();

      expect(
        service.shouldShowNewOrderNotification(
          2,
          ['server:order-3'],
          nowSec: 1000,
        ),
        isTrue,
      );
    });
  });
}
