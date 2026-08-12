import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:farm_gate_app/repositories/commitment_repository.dart';
import 'package:farm_gate_app/views/screens/product_upload_screen.dart';

class FakeDeliveryServerService extends DeliveryServerService {
  @override
  Future<Map<String, dynamic>> submitDeliveryRequest(DeliveryRequest request) async {
    return {
      'success': true,
      'data': {'orderId': 'server-123', 'orderNumber': 'DR-202601-0001'},
    };
  }
}

class FakeCommitmentRepository extends CommitmentRepository {
  @override
  Future<int> addToSyncQueue({
    required String actionType,
    required Map<String, dynamic> payload,
  }) async {
    return 77;
  }

  @override
  Future<void> deleteSyncedItem(int id) async {}
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('addRequest returns the synced request after a successful server submission', () async {
    final viewModel = DeliveryRequestViewModel(
      serverService: FakeDeliveryServerService(),
      commitmentRepo: FakeCommitmentRepository(),
    );

    final request = DeliveryRequest.create(
      farmerId: '1',
      farmerName: 'Test Farmer',
      productName: 'Maize',
      productId: 'p1',
      quantity: 10,
      unit: 'kg',
    );

    final returnedRequest = await viewModel.addRequest(request);

    expect(returnedRequest.isSynced, isTrue);
    expect(returnedRequest.serverOrderId, 'server-123');
    expect(returnedRequest.metadata['syncError'], isNull);
  });
}
