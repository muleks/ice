import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:farm_gate_app/models/order.dart';
import 'package:farm_gate_app/models/farmer.dart';
import 'package:farm_gate_app/models/commitment.dart';
import 'package:farm_gate_app/providers/providers.dart';
import 'package:farm_gate_app/repositories/commitment_repository.dart';
import 'package:farm_gate_app/repositories/farmer_repository.dart';

class AdminPanelScreen extends ConsumerStatefulWidget {
  const AdminPanelScreen({super.key});

  @override
  ConsumerState<AdminPanelScreen> createState() => _AdminPanelScreenState();
}

class _AdminPanelScreenState extends ConsumerState<AdminPanelScreen> {
  final CommitmentRepository _commitmentRepo = CommitmentRepository();
  final FarmerRepository _farmerRepo = FarmerRepository();
  bool _isLoading = true;
  String _activeTab = 'Orders';
  List<Order> _orders = [];
  List<Farmer> _farmers = [];
  List<Commitment> _commitments = [];

  @override
  void initState() {
    super.initState();
    _loadAdminData();
  }

  Future<void> _loadAdminData() async {
    setState(() {
      _isLoading = true;
    });

    final orders = await _commitmentRepo.getAllOrders();
    final farmers = await _farmerRepo.getAllFarmers();
    final commitments = await _commitmentRepo.getAllCommitments();

    orders.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    farmers.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    commitments.sort((a, b) => b.committedAt.compareTo(a.committedAt));

    if (!mounted) return;
    setState(() {
      _orders = orders;
      _farmers = farmers;
      _commitments = commitments;
      _isLoading = false;
    });
  }

  Future<void> _refresh() async {
    await _loadAdminData();
  }

  bool _isFarmerBlocked(Farmer farmer) {
    final s = farmer.status.toUpperCase();
    return s == 'BANNED' || s == 'SUSPENDED';
  }

  Widget _buildTab(String title) {
    final selected = _activeTab == title;
    return ChoiceChip(
      label: Text(title),
      selected: selected,
      selectedColor: Colors.green.shade700,
      onSelected: (_) {
        setState(() {
          _activeTab = title;
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentFarmerAsync = ref.watch(currentFarmerProvider);

    return currentFarmerAsync.when(
      data: (farmer) {
        if (farmer == null || !farmer.isAdmin) {
          return Scaffold(
            appBar: AppBar(
              title: const Text('Admin Panel'),
              backgroundColor: Colors.green.shade700,
            ),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.lock_outline, size: 72, color: Colors.orange),
                    const SizedBox(height: 16),
                    const Text(
                      'Access denied',
                      style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'This section is reserved for administrators only.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 16, color: Colors.grey),
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton(
                      onPressed: () => Navigator.pushReplacementNamed(context, '/'),
                      child: const Text('Return to Home'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        return Scaffold(
          appBar: AppBar(
        title: const Text('Admin Panel'),
        backgroundColor: Colors.green.shade700,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _refresh,
            tooltip: 'Refresh Admin Data',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Admin Dashboard',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _buildTab('Orders'),
                      _buildTab('Farmers'),
                      _buildTab('Gate'),
                      _buildTab('Reports'),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: _buildActiveTab(context),
                  ),
                ],
              ),
            ),
        );
      },
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (_, __) => Scaffold(
        appBar: AppBar(
          title: const Text('Admin Panel'),
          backgroundColor: Colors.red,
        ),
        body: const Center(
          child: Text('Error loading admin panel'),
        ),
      ),
    );
  }

  Widget _buildActiveTab(BuildContext context) {
    switch (_activeTab) {
      case 'Farmers':
        return _buildFarmersTab();
      case 'Gate':
        return _buildGateTab();
      case 'Reports':
        return _buildReportsTab();
      default:
        return _buildOrdersTab();
    }
  }

  Widget _buildOrdersTab() {
    final openOrders = _orders.where((o) => o.isOpen || o.isCommitted).toList();
    return openOrders.isEmpty
        ? _buildEmptyState('No active orders available.')
        : ListView.separated(
            itemCount: openOrders.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final order = openOrders[index];
              return _buildOrderCard(order);
            },
          );
  }

  Widget _buildOrderCard(Order order) {
    final remaining = order.remainingQuantity;
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    order.productType,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
                Chip(
                  label: Text(order.displayStatus),
                  backgroundColor: order.isOpen ? Colors.green.shade50 : Colors.grey.shade200,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 12,
              runSpacing: 6,
              children: [
                _buildInfoLabel('Needed', '${order.totalNeeded.toStringAsFixed(1)} KG'),
                _buildInfoLabel('Approved', '${order.approvedQuantity.toStringAsFixed(1)} KG'),
                _buildInfoLabel('Remaining', '${remaining.toStringAsFixed(1)} KG'),
                _buildInfoLabel('Deadline', order.deadline ?? 'None'),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                ElevatedButton(
                  onPressed: order.isCancelled || order.isClosed ? null : () => _showOrderAdjustmentDialog(order),
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.blue),
                  child: const Text('Adjust'),
                ),
                const SizedBox(width: 10),
                OutlinedButton(
                  onPressed: order.isCancelled ? null : () => _confirmCancelOrder(order),
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoLabel(String title, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontSize: 12, color: Colors.grey)),
        const SizedBox(height: 2),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
      ],
    );
  }

  Future<void> _showOrderAdjustmentDialog(Order order) async {
    final controller = TextEditingController(text: order.totalNeeded.toStringAsFixed(1));
    final messenger = ScaffoldMessenger.of(context);
    final result = await showDialog<double?>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Adjust Order Quantity'),
        content: TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'New total needed (KG)',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              final value = double.tryParse(controller.text);
              Navigator.pop(context, value);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (result == null) return;
    if (result < order.approvedQuantity) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Total needed cannot be less than approved quantity.'), backgroundColor: Colors.orange),
      );
      return;
    }

    final updated = order.copyWith(totalNeeded: result);
    await _commitmentRepo.updateOrder(updated);
    await _loadAdminData();
    if (!mounted) return;
    messenger.showSnackBar(
      const SnackBar(content: Text('Order quantity updated'), backgroundColor: Colors.green),
    );
  }

  Future<void> _confirmCancelOrder(Order order) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel Order'),
        content: Text('Are you sure you want to cancel the order for ${order.productType}?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('No')),
          ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Yes, cancel')),
        ],
      ),
    );

    if (confirmed != true) return;

    final updated = order.copyWith(status: 'CANCELLED');
    await _commitmentRepo.updateOrder(updated);
    await _loadAdminData();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Order cancelled'), backgroundColor: Colors.red),
    );
  }

  Widget _buildFarmersTab() {
    return _farmers.isEmpty
        ? _buildEmptyState('No farmers registered yet.')
        : ListView.separated(
            itemCount: _farmers.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final farmer = _farmers[index];
              final blocked = _isFarmerBlocked(farmer);
              return Card(
                elevation: 2,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                child: ListTile(
                  title: Text(farmer.name),
                  subtitle: Text('${farmer.phone} • ${farmer.nationalId}'),
                  trailing: ElevatedButton(
                    onPressed: () => _toggleFarmerStatus(farmer),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: blocked ? Colors.green : Colors.red,
                    ),
                    child: Text(blocked ? 'Unblock' : 'Block'),
                  ),
                ),
              );
            },
          );
  }

  Future<void> _toggleFarmerStatus(Farmer farmer) async {
    final blocked = _isFarmerBlocked(farmer);
    final status = blocked ? 'ACTIVE' : 'BANNED';
    final updatedFarmer = farmer.copyWith(status: status);
    await _farmerRepo.updateFarmer(updatedFarmer);
    await _loadAdminData();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(blocked ? 'Farmer unblocked' : 'Farmer blocked'), backgroundColor: Colors.green),
    );
  }

  Widget _buildGateTab() {
    final pending = _commitments.where((c) => c.status == 'PENDING' || c.status == 'APPROVED').toList();
    return pending.isEmpty
        ? _buildEmptyState('No gate deliveries waiting for verification.')
        : ListView.separated(
            itemCount: pending.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final commitment = pending[index];
              return _buildCommitmentCard(commitment);
            },
          );
  }

  Widget _buildCommitmentCard(Commitment commitment) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Commitment #${commitment.id ?? 'N/A'}',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
                Chip(
                  label: Text(commitment.status ?? 'PENDING'),
                  backgroundColor: commitment.status == 'APPROVED' ? Colors.green.shade50 : Colors.orange.shade50,
                ),
              ],
            ),
            const SizedBox(height: 10),
            _buildInfoLabel('Order ID', commitment.orderId.toString()),
            _buildInfoLabel('Farmer Name', commitment.farmerName ?? 'N/A'),
            _buildInfoLabel('Farmer Phone', commitment.farmerPhone ?? 'N/A'),
            _buildInfoLabel('Farmer ID', commitment.farmerNationalId ?? 'N/A'),
            _buildInfoLabel('Quantity', '${commitment.quantityOffered.toStringAsFixed(1)} KG'),
            const SizedBox(height: 12),
            Row(
              children: [
                ElevatedButton(
                  onPressed: () => _showVerificationDialog(commitment),
                  child: const Text('Verify Delivery'),
                ),
                const SizedBox(width: 10),
                OutlinedButton(
                  onPressed: () => _rejectDelivery(commitment),
                  child: const Text('Reject'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showVerificationDialog(Commitment commitment) async {
    final controller = TextEditingController(text: commitment.quantityOffered.toStringAsFixed(1));
    final actualWeight = await showDialog<double?>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Verify Delivery'),
        content: TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Actual delivered weight (KG)',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              final value = double.tryParse(controller.text);
              Navigator.pop(context, value);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (actualWeight == null) return;
    final tolerance = commitment.quantityOffered * 0.05;
    final approved = actualWeight >= commitment.quantityOffered - tolerance;
    final updated = commitment.copyWith(status: approved ? 'DELIVERED' : 'REJECTED');
    await _commitmentRepo.updateCommitment(updated);
    await _loadAdminData();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(approved ? 'Delivery verified' : 'Delivery rejected'),
        backgroundColor: approved ? Colors.green : Colors.red,
      ),
    );
  }

  Future<void> _rejectDelivery(Commitment commitment) async {
    final updated = commitment.copyWith(status: 'REJECTED');
    await _commitmentRepo.updateCommitment(updated);
    await _loadAdminData();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Delivery marked rejected'), backgroundColor: Colors.orange),
    );
  }

  Widget _buildReportsTab() {
    final statusCounts = <String, int>{};
    for (final order in _orders) {
      final status = order.displayStatus;
      statusCounts[status] = (statusCounts[status] ?? 0) + 1;
    }

    final commitmentCounts = <String, int>{};
    for (final commitment in _commitments) {
      final status = (commitment.status ?? 'PENDING').toUpperCase();
      commitmentCounts[status] = (commitmentCounts[status] ?? 0) + 1;
    }

    final farmerCounts = <String, int>{};
    for (final farmer in _farmers) {
      final status = farmer.status.toUpperCase();
      farmerCounts[status] = (farmerCounts[status] ?? 0) + 1;
    }

    return ListView(
      children: [
        _buildReportTile('Orders by Status', statusCounts),
        _buildReportTile('Commitments by Status', commitmentCounts),
        _buildReportTile('Farmers by Status', farmerCounts),
        const SizedBox(height: 16),
        Card(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Quick Metrics', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                _buildInfoLabel('Total Orders', '${_orders.length}'),
                _buildInfoLabel('Total Farmers', '${_farmers.length}'),
                _buildInfoLabel('Total Commitments', '${_commitments.length}'),
                _buildInfoLabel('Open/Committed Orders', '${_orders.where((o) => o.isOpen || o.isCommitted).length}'),
                _buildInfoLabel('Pending Commitments', '${_commitments.where((c) => c.status == 'PENDING').length}'),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildReportTile(String title, Map<String, int> data) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            for (final entry in data.entries)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(entry.key),
                    Text(entry.value.toString(), style: const TextStyle(fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(String message) {
    return Center(
      child: Text(
        message,
        style: TextStyle(fontSize: 16, color: Colors.grey.shade600),
      ),
    );
  }
}
