import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:farm_gate_app/models/order.dart';
import 'package:farm_gate_app/repositories/commitment_repository.dart';
import 'package:farm_gate_app/services/remote_server_service.dart';

class OrderViewModel extends StateNotifier<List<Order>> {
  OrderViewModel() : super([]);

  /// Tracks newly added orders that haven't been shown to user yet
  List<Order> _newOrders = [];
  
  List<Order> getAndClearNewOrders() {
    final newOrders = List<Order>.from(_newOrders);
    _newOrders.clear();
    return newOrders;
  }

  Future<void> _mergeRemoteOrders(CommitmentRepository repo, List<Order> remoteOrders) async {
    final local = await repo.getAllOrders();
    final byServerId = {for (final o in local) if (o.serverId != null) o.serverId!: o};

    _newOrders = [];
    for (final remoteOrder in remoteOrders) {
      final localMatch = remoteOrder.serverId != null ? byServerId[remoteOrder.serverId!] : null;
      if (localMatch != null) {
        final merged = _mergeOrder(localMatch, remoteOrder);
        await repo.updateOrder(merged);
      } else {
        await repo.insertOrder(remoteOrder);
        _newOrders.add(remoteOrder); // Track as newly added
      }
    }
  }

  Future<void> mergeRemoteOrders(List<Order> remoteOrders) async {
    if (remoteOrders.isEmpty) return;
    final repo = CommitmentRepository();
    await _mergeRemoteOrders(repo, remoteOrders);
    final mergedOrders = await repo.getAllOrders();
    mergedOrders.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    state = mergedOrders;
  }

  Order _mergeOrder(Order local, Order remote) {
    final localStatus = (local.status ?? 'OPEN').toUpperCase();
    final remoteStatus = (remote.status ?? 'OPEN').toUpperCase();
    final mergedStatus = _resolveStatus(localStatus, remoteStatus);
    final mergedApproved = local.approvedQuantity > remote.approvedQuantity ? local.approvedQuantity : remote.approvedQuantity;

    return Order(
      id: local.id,
      serverId: local.serverId ?? remote.serverId,
      productType: remote.productType,
      totalNeeded: remote.totalNeeded,
      approvedQuantity: mergedApproved,
      deadline: remote.deadline ?? local.deadline,
      status: mergedStatus,
      createdAt: local.createdAt,
    );
  }

  String _resolveStatus(String local, String remote) {
    if (remote == 'OPEN' && (local == 'COMMITTED' || local == 'CLOSED' || local == 'CANCELLED')) {
      return local;
    }
    return remote;
  }

  Future<void> loadOrders() async {
    final repo = CommitmentRepository();
    final remote = RemoteServerService();

    final localOrders = await repo.getAllOrders();
    localOrders.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    state = localOrders;

    final available = await remote.isAvailable();
    if (!available) return;

    try {
      final fetchedOrders = localOrders.isEmpty
          ? await remote.fetchOpenOrders()
          : await remote.fetchNewOrders();
      if (fetchedOrders.isNotEmpty) {
        await _mergeRemoteOrders(repo, fetchedOrders);
      }
    } catch (_) {
      // ignore and keep the local DB state
    }

    final mergedOrders = await repo.getAllOrders();
    mergedOrders.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    state = mergedOrders;
  }

  Future<void> refreshOrders() async {
    await loadOrders();
  }

  void appendOrder(Order order) {
    final existing = state.where((item) => item.id == order.id || item.serverId == order.serverId).toList();
    if (existing.isNotEmpty) {
      state = [
        for (final item in state)
          if (item.id == order.id || item.serverId == order.serverId) order else item,
      ];
    } else {
      state = [order, ...state];
      _newOrders.add(order); // Track as newly added
    }
  }
}

final orderViewModelProvider = StateNotifierProvider<OrderViewModel, List<Order>>(
  (ref) => OrderViewModel(),
);