import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:farm_gate_app/repositories/commitment_repository.dart';
import 'package:farm_gate_app/views/screens/product_upload_screen.dart';

class FakeDeliveryServerService extends DeliveryServerService {
  final List<Map<String, dynamic>> requests;

  FakeDeliveryServerService({this.requests = const []});

  @override
  Future<Map<String, dynamic>> submitDeliveryRequest(DeliveryRequest request) async {
    return {
      'success': true,
      'data': {'orderId': 'server-123', 'orderNumber': 'DR-202601-0001'},
    };
  }

  @override
  Future<List<Map<String, dynamic>>> fetchUnifiedRequests({String? farmerId, String? status}) async {
    return requests;
  }
}

class FakeCommitmentRepository extends CommitmentRepository {
  List<Map<String, dynamic>> localRows = [];

  @override
  Future<int> addToSyncQueue({
    required String actionType,
    required Map<String, dynamic> payload,
  }) async {
    return 77;
  }

  @override
  Future<void> deleteSyncedItem(int id) async {}

  @override
  Future<List<Map<String, dynamic>>> getDeliveryRequestsByFarmerId(int farmerId) async {
    return localRows;
  }

  @override
  Future<Map<String, dynamic>?> getDeliveryRequestByClientRequestId(String clientRequestId) async {
    return null;
  }

  @override
  Future<int> insertDeliveryRequest(Map<String, dynamic> data) async => 1;

  @override
  Future<int> updateDeliveryRequestByClientRequestId(String clientRequestId, Map<String, dynamic> data) async => 1;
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

  test('server numeric ID reconciles with local dr-prefixed client ID', () async {
    final localRequest = DeliveryRequest.create(
      farmerId: '1',
      farmerName: 'Test Farmer',
      productName: 'Sweet Potatoes',
      productId: 'prod_11',
      quantity: 13,
      unit: 'KG',
    );
    final repository = FakeCommitmentRepository()
      ..localRows = [localRequest.copyWith(orderNumber: 'DR-202608-0001').toDbMap()];
    final viewModel = DeliveryRequestViewModel(
      serverService: FakeDeliveryServerService(
        requests: [
          {
            'id': localRequest.id.substring(3),
            'quantity': 13,
            'productName': 'Sweet Potatoes',
            'farmerId': '1',
            'status': 'PENDING',
          },
        ],
      ),
      commitmentRepo: repository,
    );

    await viewModel.loadDeliveryRequests(1);

    expect(viewModel.state, hasLength(1));
    expect(viewModel.state.single.id, localRequest.id);
  });

  test('invalid fallback order numbers are excluded from the list', () async {
    final repository = FakeCommitmentRepository();
    final viewModel = DeliveryRequestViewModel(
      serverService: FakeDeliveryServerService(
        requests: [
          {
            'id': 'server-invalid',
            'quantity': 13,
            'productName': 'Sweet Potatoes',
            'farmerId': '1',
            'status': 'PENDING',
          },
        ],
      ),
      commitmentRepo: repository,
    );

    await viewModel.loadDeliveryRequests(1);

    expect(viewModel.state, isEmpty);
  });
}
