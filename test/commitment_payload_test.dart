import 'package:flutter_test/flutter_test.dart';
import 'package:farm_gate_app/models/commitment.dart';

void main() {
  test('commitment payload includes remote order and farmer server ids for sync', () {
    final commitment = Commitment(
      orderId: 12190,
      farmerId: 1,
      quantityOffered: 30,
      committedAt: '2026-07-07T16:07:15.631089',
      orderServerId: 'ICM-2026-test-order',
      farmerServerId: 'FARMER-TEST-UUID',
    );

    final payload = commitment.toJson();

    expect(payload['order_id'], 12190);
    expect(payload['order_server_id'], 'ICM-2026-test-order');
    expect(payload['farmer_server_id'], 'FARMER-TEST-UUID');
  });
}
