import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:farm_gate_app/models/commitment.dart';
import 'package:farm_gate_app/providers/providers.dart';
import 'package:farm_gate_app/viewmodels/commitment_viewmodel.dart';

class CommitmentScreen extends ConsumerStatefulWidget {
  const CommitmentScreen({super.key});

  @override
  ConsumerState<CommitmentScreen> createState() => _CommitmentScreenState();
}

class _CommitmentScreenState extends ConsumerState<CommitmentScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(commitmentViewModelProvider.notifier).loadCommitments(
        farmerId: ref.read(currentFarmerIdProvider),
      );
    });
  }

  Future<void> _refreshCommitments() async {
    await ref.read(commitmentViewModelProvider.notifier).loadCommitments(
      farmerId: ref.read(currentFarmerIdProvider),
    );
  }

  @override
  Widget build(BuildContext context) {
    final commitments = ref.watch(commitmentViewModelProvider);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.green.shade700,
        title: const Text('Commitments'),
      ),
      body: RefreshIndicator(
        onRefresh: _refreshCommitments,
        child: commitments.isEmpty
            ? ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: 120),
                  Center(
                    child: Text(
                      'No commitments found. Pull down to refresh.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 16, color: Colors.black54),
                    ),
                  ),
                ],
              )
            : ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: commitments.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final commitment = commitments[index];
                  return _buildCommitmentCard(commitment);
                },
              ),
      ),
    );
  }

  Widget _buildCommitmentCard(Commitment commitment) {
    final status = (commitment.status ?? 'PENDING').toUpperCase();
    final syncStatus = (commitment.syncStatus ?? 'PENDING').toUpperCase();
    final statusColor = status == 'APPROVED'
        ? Colors.green
        : status == 'REJECTED'
            ? Colors.red
            : status == 'DELIVERED'
                ? Colors.blue
                : Colors.orange;

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    commitment.farmerName ?? 'Farmer ${commitment.farmerId}',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                ),
                Chip(
                  label: Text(status),
                  backgroundColor: statusColor.withAlpha((0.16 * 255).round()),
                  labelStyle: TextStyle(
                    color: statusColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text('Order ID: ${commitment.orderId}'),
            Text('Quantity offered: ${commitment.quantityOffered.toStringAsFixed(1)} KG'),
            Text('Committed at: ${commitment.committedAt}'),
            if (commitment.approvedAt != null) Text('Approved at: ${commitment.approvedAt}'),
            if (status == 'PENDING')
              const Padding(
                padding: EdgeInsets.only(top: 8.0),
                child: Text(
                  'Awaiting admin approval before delivery can begin.',
                  style: TextStyle(color: Colors.orange, fontWeight: FontWeight.w600),
                ),
              ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Sync: $syncStatus',
                  style: TextStyle(
                    color: syncStatus == 'SYNCED' ? Colors.green : Colors.orange,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  commitment.orderServerId != null ? 'Order ${commitment.orderServerId}' : '',
                  style: const TextStyle(color: Colors.black54),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
