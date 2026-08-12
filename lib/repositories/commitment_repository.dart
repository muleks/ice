import 'dart:convert';
import 'package:farm_gate_app/database/database_helper.dart';
import 'package:farm_gate_app/models/commitment.dart';
import 'package:farm_gate_app/models/order.dart';

class CommitmentRepository {
  final DatabaseHelper _dbHelper = DatabaseHelper();

  // Commitment operations
  Future<int> insertCommitment(Commitment commitment) async {
    return await _dbHelper.insert('commitments', {
      'order_server_id': commitment.orderServerId,
      'farmer_server_id': commitment.farmerServerId,
      'order_id': commitment.orderId,
      'farmer_id': commitment.farmerId,
      'farmer_name': commitment.farmerName,
      'farmer_phone': commitment.farmerPhone,
      'farmer_national_id': commitment.farmerNationalId,
      'quantity_offered': commitment.quantityOffered,
      'status': commitment.status,
      'qr_code_data': commitment.qrCodeData,
      'sync_status': commitment.syncStatus,
      'committed_at': commitment.committedAt,
      'approved_at': commitment.approvedAt,
    });
  }

  Future<List<Commitment>> getAllCommitments() async {
    final data = await _dbHelper.queryAll('commitments');
    return data.map((json) => _commitmentFromMap(json)).toList();
  }

  Future<Commitment?> getCommitmentById(int id) async {
    final data = await _dbHelper.query(
      'commitments',
      where: 'id = ?',
      whereArgs: [id],
    );
    if (data.isNotEmpty) {
      return _commitmentFromMap(data.first);
    }
    return null;
  }

  Future<Commitment?> getCommitment(int id) async {
    return await getCommitmentById(id);
  }

  Future<List<Commitment>> getCommitmentsByOrderId(int orderId) async {
    final data = await _dbHelper.query(
      'commitments',
      where: 'order_id = ?',
      whereArgs: [orderId],
    );
    return data.map((json) => _commitmentFromMap(json)).toList();
  }

  Future<Commitment?> getCommitmentByOrderAndFarmer(int orderId, int farmerId) async {
    final data = await _dbHelper.query(
      'commitments',
      where: 'order_id = ? AND farmer_id = ?',
      whereArgs: [orderId, farmerId],
      orderBy: 'committed_at DESC',
    );
    if (data.isNotEmpty) {
      return _commitmentFromMap(data.first);
    }
    return null;
  }

  Future<List<Commitment>> getCommitmentsByFarmerId(int farmerId) async {
    final data = await _dbHelper.query(
      'commitments',
      where: 'farmer_id = ?',
      whereArgs: [farmerId],
    );
    return data.map((json) => _commitmentFromMap(json)).toList();
  }

  Future<Commitment?> getCommitmentByServerId(String serverId) async {
    final data = await _dbHelper.query(
      'commitments',
      where: 'server_id = ?',
      whereArgs: [serverId],
    );
    if (data.isNotEmpty) {
      return _commitmentFromMap(data.first);
    }
    return null;
  }

  Future<Commitment?> findPendingCommitmentByPayload(Map<String, dynamic> payload) async {
    final orderId = payload['order_id'];
    final farmerId = payload['farmer_id'];
    final quantityOffered = payload['quantity_offered'];
    final committedAt = payload['committed_at'];

    if (orderId == null || farmerId == null || quantityOffered == null || committedAt == null) {
      return null;
    }

    final data = await _dbHelper.query(
      'commitments',
      where: 'order_id = ? AND farmer_id = ? AND quantity_offered = ? AND committed_at = ? AND status = ?',
      whereArgs: [orderId, farmerId, quantityOffered, committedAt, 'PENDING'],
      orderBy: 'id DESC',
    );
    if (data.isNotEmpty) {
      return _commitmentFromMap(data.first);
    }
    return null;
  }

  Future<int> updateCommitment(Commitment commitment) async {
    return await _dbHelper.update(
      'commitments',
      {
        'order_server_id': commitment.orderServerId,
        'farmer_server_id': commitment.farmerServerId,
        'order_id': commitment.orderId,
        'farmer_id': commitment.farmerId,
        'farmer_name': commitment.farmerName,
        'farmer_phone': commitment.farmerPhone,
        'farmer_national_id': commitment.farmerNationalId,
        'quantity_offered': commitment.quantityOffered,
        'status': commitment.status,
        'qr_code_data': commitment.qrCodeData,
        'sync_status': commitment.syncStatus,
        'committed_at': commitment.committedAt,
        'approved_at': commitment.approvedAt,
      },
      where: 'id = ?',
      whereArgs: [commitment.id],
    );
  }

  Future<int> deleteCommitment(int id) async {
    return await _dbHelper.delete(
      'commitments',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> updateCommitmentStatus(int id, String status) async {
    return await _dbHelper.update(
      'commitments',
      {'status': status},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // Order operations
  Future<int> insertOrder(Order order) async {
    return await _dbHelper.insert('orders', {
      'server_id': order.serverId,
      'product_type': order.productType,
      'total_needed': order.totalNeeded,
      'approved_quantity': order.approvedQuantity,
      'deadline': order.deadline,
      'status': order.status,
      'created_at': order.createdAt.toIso8601String(),
    });
  }

  Future<List<Order>> getAllOrders() async {
    final data = await _dbHelper.queryAll('orders');
    return data.map((json) => _orderFromMap(json)).toList();
  }

  Future<Order?> getOrderById(int id) async {
    final data = await _dbHelper.query(
      'orders',
      where: 'id = ?',
      whereArgs: [id],
    );
    if (data.isNotEmpty) {
      return _orderFromMap(data.first);
    }
    return null;
  }

  Future<Order?> getOrderByServerId(String serverId) async {
    final data = await _dbHelper.query(
      'orders',
      where: 'server_id = ?',
      whereArgs: [serverId],
    );
    if (data.isNotEmpty) {
      return _orderFromMap(data.first);
    }
    return null;
  }

  Future<int> updateOrder(Order order) async {
    return await _dbHelper.update(
      'orders',
      {
        'server_id': order.serverId,
        'product_type': order.productType,
        'total_needed': order.totalNeeded,
        'approved_quantity': order.approvedQuantity,
        'deadline': order.deadline,
        'status': order.status,
        'created_at': order.createdAt.toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [order.id],
    );
  }

  Future<int> deleteOrder(int id) async {
    return await _dbHelper.delete(
      'orders',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> insertDeliveryRequest(Map<String, dynamic> data) async {
    return await _dbHelper.insert('delivery_requests', data);
  }

  Future<List<Map<String, dynamic>>> getDeliveryRequestsByFarmerId(int farmerId) async {
    return await _dbHelper.query(
      'delivery_requests',
      where: 'farmer_id = ?',
      whereArgs: [farmerId],
      orderBy: 'created_at DESC',
    );
  }

  Future<Map<String, dynamic>?> getDeliveryRequestByClientRequestId(String clientRequestId) async {
    final rows = await _dbHelper.query(
      'delivery_requests',
      where: 'client_request_id = ?',
      whereArgs: [clientRequestId],
      limit: 1,
    );
    return rows.isNotEmpty ? rows.first : null;
  }

  Future<Map<String, dynamic>?> getDeliveryRequestByServerId(String serverId) async {
    final rows = await _dbHelper.query(
      'delivery_requests',
      where: 'server_id = ?',
      whereArgs: [serverId],
      limit: 1,
    );
    return rows.isNotEmpty ? rows.first : null;
  }

  Future<int> updateDeliveryRequestByClientRequestId(String clientRequestId, Map<String, dynamic> data) async {
    return await _dbHelper.update(
      'delivery_requests',
      data,
      where: 'client_request_id = ?',
      whereArgs: [clientRequestId],
    );
  }

  Future<int> updateDeliveryRequestByServerId(String serverId, Map<String, dynamic> data) async {
    return await _dbHelper.update(
      'delivery_requests',
      data,
      where: 'server_id = ?',
      whereArgs: [serverId],
    );
  }

  // Sync Queue operations
  Future<int> addToSyncQueue({
    required String actionType,
    required Map<String, dynamic> payload,
  }) async {
    return await _dbHelper.insert('sync_queue', {
      'action_type': actionType,
      'payload': jsonEncode(payload),
      'status': 'PENDING',
      'retry_count': 0,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<List<Map<String, dynamic>>> getPendingSyncItems() async {
    return await _dbHelper.query(
      'sync_queue',
      where: 'status = ?',
      whereArgs: ['PENDING'],
      orderBy: 'created_at ASC',
    );
  }

  Future<void> updateSyncQueueStatus(int id, String status, {String? errorMessage}) async {
    await _dbHelper.update(
      'sync_queue',
      {
        'status': status,
        if (errorMessage != null) 'error_message': errorMessage,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> deleteSyncedItem(int id) async {
    await _dbHelper.delete(
      'sync_queue',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // Helper methods to convert from maps
  Commitment _commitmentFromMap(Map<String, dynamic> map) {
  return Commitment(
    id: map['id'],
    serverId: map['server_id'],
    orderServerId: map['order_server_id'],
    farmerServerId: map['farmer_server_id'],
    orderId: map['order_id'] ?? 0,
    farmerId: map['farmer_id'] ?? 0,
    farmerName: map['farmer_name'],
    farmerPhone: map['farmer_phone'],
    farmerNationalId: map['farmer_national_id'],
    quantityOffered: map['quantity_offered']?.toDouble() ?? 0.0,
    status: map['status'],
    qrCodeData: map['qr_code_data'],
    syncStatus: map['sync_status'],
    committedAt: map['committed_at'] ?? DateTime.now().toIso8601String(),
    approvedAt: map['approved_at'],
  );
}

  Order _orderFromMap(Map<String, dynamic> map) {
    return Order(
      id: map['id'],
      serverId: map['server_id'],
      productType: map['product_type'] ?? '',
      totalNeeded: map['total_needed']?.toDouble() ?? 0.0,
      approvedQuantity: map['approved_quantity']?.toDouble() ?? 0,
      deadline: map['deadline'],
      status: map['status'],
      createdAt: map['created_at'] != null 
          ? DateTime.parse(map['created_at']) 
          : DateTime.now(),
    );
  }
}