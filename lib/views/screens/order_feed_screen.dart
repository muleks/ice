import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:farm_gate_app/models/order.dart';
import 'package:farm_gate_app/models/commitment.dart';
import 'package:farm_gate_app/repositories/commitment_repository.dart';import 'package:farm_gate_app/repositories/farmer_repository.dart';import 'package:farm_gate_app/viewmodels/order_viewmodel.dart';
import 'package:farm_gate_app/providers/providers.dart';
import 'package:farm_gate_app/providers/incoming_order_provider.dart';
import 'package:farm_gate_app/views/screens/product_upload_screen.dart';
import 'package:farm_gate_app/services/notification_service.dart';
import 'package:farm_gate_app/services/remote_server_service.dart';
import 'package:farm_gate_app/services/socket_service.dart';
import 'package:farm_gate_app/services/sync_controller.dart';

class OrderFeedScreen extends ConsumerStatefulWidget {
  final Order? orderToCommit;

  const OrderFeedScreen({super.key, this.orderToCommit});

  @override
  ConsumerState<OrderFeedScreen> createState() => _OrderFeedScreenState();
}


class _OrderFeedScreenState extends ConsumerState<OrderFeedScreen> {
  final CommitmentRepository _commitmentRepo = CommitmentRepository();
  final RemoteServerService _remoteServerService = RemoteServerService();
  Timer? _pollTimer;
  bool _isServerAvailable = false;
  String _selectedCategory = 'Open';
  TextEditingController? _commitQuantityController;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _initializeOrders();
    });
  }

  Future<void> _initializeOrders() async {
    if (!mounted) return;
    await ref.read(orderViewModelProvider.notifier).loadOrders();
    if (!mounted) return;
    await _loadCommitments();
    if (!mounted) return;
    _startOrderPolling();
    if (!mounted) return;
    ref.read(socketServiceProvider).initialize();

    final orderToCommit = widget.orderToCommit;
    if (orderToCommit != null && mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showCommitDialog(orderToCommit);
      });
    }
  }

  void _startOrderPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 1), (_) async {
      await _checkForNewOrders();
    });
    _checkForNewOrders();
  }

  Future<void> _checkForNewOrders() async {
    if (!mounted) return;

    final available = await _remoteServerService.isAvailable();
    if (!mounted) return;
    setState(() {
      _isServerAvailable = available;
    });
    if (!available) return;

    try {
      final newOrders = await _remoteServerService.fetchNewOrders();
      await _mergeOrders(newOrders);
    } catch (_) {
      // ignore polling errors
    }
  }

  Future<void> _mergeOrders(List<Order> orders) async {
    if (orders.isEmpty) return;

    final current = ref.read(orderViewModelProvider);
    final existingServerIds = <String>{};
    final existingSignatures = <String>{};

    String makeSignature(Order o) {
      if (o.serverId != null && o.serverId!.isNotEmpty) return 'server:${o.serverId}';
      final dl = o.deadline ?? 'no_deadline';
      return 'sig:${o.productType}|${o.totalNeeded}|$dl';
    }

    for (final e in current) {
      if (e.serverId != null) existingServerIds.add(e.serverId!);
      existingSignatures.add(makeSignature(e));
    }

    var newlyAdded = 0;
    final newlySeenSignatures = <String>[];
    Order? sampleNewOrder;
    for (final order in orders) {
      final sig = makeSignature(order);
      final hasExisting = (order.serverId != null && existingServerIds.contains(order.serverId)) ||
          existingSignatures.contains(sig);

      if (!hasExisting) {
        newlyAdded += 1;
        newlySeenSignatures.add(sig);
        sampleNewOrder ??= order;
      }

      if (order.serverId != null) existingServerIds.add(order.serverId!);
      existingSignatures.add(sig);
    }

    await ref.read(orderViewModelProvider.notifier).mergeRemoteOrders(orders);

    if (newlyAdded > 0 && sampleNewOrder != null && mounted) {
      // Show incoming order call for the first new order
      ref.read(incomingOrderProvider.notifier).showIncomingOrder(sampleNewOrder);
      
      // Show notification for additional orders
      if (newlyAdded > 1) {
        await NotificationService().showNewOrdersIfNotSeen(
          newlyAdded - 1,
          newlySeenSignatures.skip(1).toList(),
          productType: null,
          quantity: null,
        );
      }
    }
  }

  Future<Order> _ensureLocalOrder(Order order) async {
    if (order.id != null) return order;

    final localOrders = await _commitmentRepo.getAllOrders();
    final localMatch = localOrders.firstWhere(
      (item) => item.serverId != null && item.serverId == order.serverId,
      orElse: () => Order(
        serverId: order.serverId,
        productType: order.productType,
        totalNeeded: order.totalNeeded,
        approvedQuantity: order.approvedQuantity,
        deadline: order.deadline,
        status: order.status,
        createdAt: order.createdAt,
      ),
    );

    if (localMatch.id != null) {
      return localMatch;
    }

    final insertedId = await _commitmentRepo.insertOrder(localMatch);
    return localMatch.copyWith(id: insertedId);
  }

  Future<void> _loadCommitments() async {
    try {
      await _commitmentRepo.getAllCommitments();
    } catch (_) {
      // ignore
    }
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _commitQuantityController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int?>(currentFarmerIdProvider, (previous, next) {
      ref.read(socketServiceProvider).updateFarmerId(next);
    });

    final orders = ref.watch(orderViewModelProvider);
    final pendingSyncCount = ref.watch(pendingSyncCountProvider);
    // Define available categories
    final categories = [
      'Open',
      'Committed',
      'Closed',
      'Cancelled',
    ];

    // Map selected category to a matcher function (uses commitments map)
    bool matchesCategory(Order o) {
      switch (_selectedCategory) {
        case 'Open':
          return o.isOpen && !o.isCommitted && o.approvedQuantity == 0;
        case 'Committed':
          return o.isCommitted || o.approvedQuantity > 0;
        case 'Closed':
          return o.isClosed;
        case 'Cancelled':
          return o.isCancelled;
        default:
          return true;
      }
    }

    final filteredOrders = orders.where(matchesCategory).toList();

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.green.shade700,
        title: const Text('Orders'),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 8),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: _isServerAvailable ? Colors.green.shade50 : Colors.grey.shade200,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.cloud,
                  size: 14,
                  color: _isServerAvailable ? Colors.green.shade700 : Colors.grey.shade700,
                ),
                const SizedBox(width: 4),
                Text(
                  _isServerAvailable ? 'Server online' : 'Server offline',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: _isServerAvailable ? Colors.green.shade700 : Colors.grey.shade700,
                  ),
                ),
              ],
            ),
          ),
          if (pendingSyncCount > 0)
            Stack(
              children: [
                IconButton(
                  icon: const Icon(Icons.cloud_queue),
                  onPressed: () {
                    ref.read(orderViewModelProvider.notifier).refreshOrders();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Refreshing orders...'),
                        duration: Duration(seconds: 1),
                      ),
                    );
                  },
                ),
                Positioned(
                  right: 4,
                  top: 4,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: Colors.red,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '$pendingSyncCount',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              ref.read(orderViewModelProvider.notifier).refreshOrders();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Refreshing orders...'),
                  duration: Duration(seconds: 1),
                ),
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // Category chips
          // Debug info (shows total loaded orders and a sample) to help diagnose remote fetches
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(color: Colors.grey[50], borderRadius: BorderRadius.circular(8)),
              child: Text(
                orders.isNotEmpty
                  ? 'Loaded ${orders.length} orders — sample: serverId=${orders.first.serverId ?? 'n/a'} status=${orders.first.status ?? 'n/a'}'
                  : 'Loaded ${orders.length} orders',
                style: TextStyle(fontSize: 12, color: Colors.grey[700]),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: categories.map((cat) {
                  final selected = _selectedCategory == cat;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(cat),
                      selected: selected,
                      onSelected: (v) {
                        setState(() {
                          _selectedCategory = cat;
                        });
                      },
                      selectedColor: Colors.green[700],
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          Expanded(
            child: filteredOrders.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.inbox, size: 64, color: Colors.grey),
                        const SizedBox(height: 16),
                        Text(
                          'No orders for "$_selectedCategory"',
                          style: const TextStyle(fontSize: 18, color: Colors.grey),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Pull down to refresh',
                          style: TextStyle(fontSize: 14, color: Colors.grey),
                        ),
                      ],
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: () async {
                      await ref.read(orderViewModelProvider.notifier).refreshOrders();
                    },
                    child: ListView.builder(
                      itemCount: filteredOrders.length,
                      itemBuilder: (context, index) {
                        final order = filteredOrders[index];
                        return _OrderCard(
                          order: order,
                          isServerAvailable: _isServerAvailable,
                          onTap: () => _showCommitDialog(order),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _showCommitDialog(Order order) async {
    _commitQuantityController?.dispose();
    _commitQuantityController = TextEditingController();

    final farmerId = ref.read(currentFarmerIdProvider);
    final localOrder = await _ensureLocalOrder(order);
    final existingCommitment = farmerId != null && localOrder.id != null
        ? await _commitmentRepo.getCommitmentByOrderAndFarmer(localOrder.id!, farmerId)
        : null;
    final hasExistingCommitment = existingCommitment != null;

    if (!mounted) return;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (dialogContext) {
        final remaining = localOrder.remainingQuantity.toStringAsFixed(1);
        final isOrderClosed = localOrder.remainingQuantity <= 0 || hasExistingCommitment;

        return SafeArea(
          bottom: true,
          child: Padding(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 16,
              bottom: MediaQuery.of(dialogContext).viewInsets.bottom + MediaQuery.of(dialogContext).viewPadding.bottom + 24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Text(
                  'Commit to ${order.productType}',
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                Card(
                  color: Colors.grey[100],
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Order details',
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                            ),
                            Chip(
                              label: Text(
                                order.displayStatus.toUpperCase(),
                                style: const TextStyle(color: Colors.white),
                              ),
                              backgroundColor: order.remainingQuantity > 0 ? Colors.green : Colors.red,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text('Total needed: ${order.totalNeeded} KG'),
                        Text('Approved: ${order.approvedQuantity} KG'),
                        Text(
                          'Remaining: $remaining KG',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: order.remainingQuantity > 0 ? Colors.green : Colors.red,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (hasExistingCommitment)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: Colors.orange.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.orange.shade200),
                    ),
                    child: Text(
                      'You already committed ${existingCommitment.quantityOffered.toStringAsFixed(1)} KG to this order. No more commitments are allowed for this farmer.',
                      style: TextStyle(color: Colors.orange.shade900, fontSize: 13),
                    ),
                  )
                else
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextFormField(
                        controller: _commitQuantityController,
                        decoration: InputDecoration(
                          labelText: 'Quantity (KG)',
                          border: const OutlineInputBorder(),
                          hintText: 'Enter quantity to commit',
                          suffixText: 'max $remaining',
                        ),
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        enabled: !isOrderClosed,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Choose a commitment type',
                        style: TextStyle(color: Colors.grey[700], fontSize: 13),
                      ),
                      const SizedBox(height: 12),
                    ],
                  ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: isOrderClosed
                            ? null
                            : () async {
                                final quantity = double.tryParse(_commitQuantityController?.text ?? '') ?? 0;
                                if (quantity > 0 && quantity <= localOrder.remainingQuantity) {
                                  Navigator.pop(dialogContext);
                                  await _commitToOrder(order, quantity);
                                } else {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Please enter a valid partial quantity'),
                                      backgroundColor: Colors.orange,
                                    ),
                                  );
                                }
                              },
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                        child: const Text('Commit Partial'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: isOrderClosed
                            ? null
                            : () async {
                                Navigator.pop(dialogContext);
                                await _commitToOrder(order, localOrder.remainingQuantity);
                              },
                        child: const Text('Commit Full Supply'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (isOrderClosed)
                  const Text(
                    'This order is already complete and cannot be committed to.',
                    style: TextStyle(color: Colors.redAccent),
                  ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _commitToOrder(Order order, double quantity) async {
    try {
      final farmerId = ref.read(currentFarmerIdProvider);
      
      if (farmerId == null) {
        throw Exception('Farmer not logged in');
      }

      final localOrder = await _ensureLocalOrder(order);
      if (localOrder.id == null) {
        throw Exception('Unable to resolve local order record');
      }

      final existing = await _commitmentRepo.getCommitmentByOrderAndFarmer(localOrder.id!, farmerId);
      if (existing != null) {
        throw Exception('You already have a commitment for this order');
      }

      if (localOrder.remainingQuantity <= 0 || !(localOrder.isOpen || localOrder.isCommitted)) {
        throw Exception('This order is no longer available for commitment');
      }

      // Fetch farmer details for the commitment
      final farmerRepo = FarmerRepository();
      final farmer = await farmerRepo.getFarmerById(farmerId);

      final commitment = Commitment(
        orderId: localOrder.id!,
        orderServerId: localOrder.serverId,
        farmerId: farmerId,
        farmerName: farmer?.name,
        farmerPhone: farmer?.phone,
        farmerNationalId: farmer?.nationalId,
        quantityOffered: quantity,
        status: 'PENDING',
        syncStatus: 'PENDING',
        committedAt: DateTime.now().toIso8601String(),
        approvedAt: null,
      );
      
      final insertedCommitmentId = await _commitmentRepo.insertCommitment(commitment);
      final savedCommitment = commitment.copyWith(id: insertedCommitmentId);

      // enqueue for sync
      final syncItemId = await _commitmentRepo.addToSyncQueue(
        actionType: 'COMMITMENT_CREATE',
        payload: savedCommitment.toJson(),
      );

      final newApprovedQuantity = localOrder.approvedQuantity + quantity;
      final newStatus = newApprovedQuantity >= localOrder.totalNeeded ? 'CLOSED' : 'COMMITTED';
      
      final updatedOrder = localOrder.copyWith(
        approvedQuantity: newApprovedQuantity,
        status: newStatus,
      );
      await _commitmentRepo.updateOrder(updatedOrder);
      final persistedOrder = await _commitmentRepo.getOrderById(localOrder.id!);
      developer.log(
        'Commit persisted order status=${persistedOrder?.status} approved=${persistedOrder?.approvedQuantity} id=${persistedOrder?.id}',
        name: 'OrderFeed',
      );
      
      await ref.read(orderViewModelProvider.notifier).refreshOrders();
      final refreshedOrder = ref.read(orderViewModelProvider).firstWhere(
        (o) => o.id == localOrder.id || o.serverId == localOrder.serverId,
        orElse: () => updatedOrder,
      );
      developer.log(
        'OrderViewModel refreshed order status=${refreshedOrder.status} approved=${refreshedOrder.approvedQuantity} id=${refreshedOrder.id}',
        name: 'OrderFeed',
      );
      await _loadCommitments();

      final serverAvailable = await _remoteServerService.isAvailable();
      var networkMessage = '';
      if (serverAvailable) {
        final remoteResponse = await _remoteServerService.sendCommitmentFromPayload(savedCommitment.toJson());
        if (remoteResponse != null) {
          await _commitmentRepo.updateCommitment(savedCommitment.copyWith(syncStatus: 'SYNCED'));
          await _commitmentRepo.updateSyncQueueStatus(syncItemId, 'SYNCED');
          await _commitmentRepo.deleteSyncedItem(syncItemId);
          networkMessage = ' and submitted to server';
        }
      }

      // trigger immediate sync for any remaining pending items
      try {
        await ref.read(syncControllerProvider).runImmediateSync();
      } catch (_) {}

      final currentFarmerId = ref.read(currentFarmerIdProvider);
      if (currentFarmerId != null) {
        await ref.read(deliveryRequestProvider.notifier).loadDeliveryRequests(currentFarmerId);
      }
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✅ Committed $quantity KG to ${order.productType}$networkMessage'),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ Commitment failed: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }
}

// Order Card Widget
class _OrderCard extends StatelessWidget {
  final Order order;
  final bool isServerAvailable;
  final VoidCallback onTap;

  const _OrderCard({
    required this.order,
    required this.isServerAvailable,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        elevation: 2,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Order ID: ${order.serverId ?? order.id ?? 'N/A'}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      color: order.isCancelled
                          ? Colors.red
                          : order.isCommitted
                              ? Colors.blue
                              : order.isClosed
                                  ? Colors.grey
                                  : Colors.green,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      order.displayStatus.toUpperCase(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Tap for details',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey[600],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

}
