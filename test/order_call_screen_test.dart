import 'package:flutter_test/flutter_test.dart';
import 'package:farm_gate_app/views/screens/order_call_screen.dart';

void main() {
  group('OrderCallScreen persistence rules', () {
    test('only accepted calls should be recorded', () {
      expect(OrderCallScreen.shouldRecordCallHistory('ACCEPTED'), isTrue);
      expect(OrderCallScreen.shouldRecordCallHistory('REJECTED'), isFalse);
      expect(OrderCallScreen.shouldRecordCallHistory('TIMEOUT'), isFalse);
    });
  });
}
