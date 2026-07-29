import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:farm_gate_app/models/commitment.dart';
import 'package:farm_gate_app/services/remote_server_service.dart';
import 'package:farm_gate_app/services/sync_service.dart';
import 'package:farm_gate_app/repositories/commitment_repository.dart';
import 'package:farm_gate_app/providers/providers.dart';

final syncControllerProvider = Provider<SyncController>((ref) {
  final c = SyncController(ref);
  ref.onDispose(() => c.dispose());
  return c;
});

class SyncController {
  final Ref ref;
  final SyncService _syncService = SyncService();
  final RemoteServerService _remote = RemoteServerService();
  final CommitmentRepository _repo = CommitmentRepository();

  Timer? _timer;

  SyncController(this.ref) {
    // start periodic sync
    _start();

    // listen to farmer changes to fetch approvals
    ref.listen<int?>(currentFarmerIdProvider, (previous, next) {
      if (next != null) {
        fetchApprovalsForFarmer(next);
      }
    });
  }

  void _start() {
    _timer = Timer.periodic(const Duration(seconds: 10), (_) async {
      await _tick();
    });
    // run once immediately
    _tick();
  }

  Future<void> _tick() async {
    final available = await _remote.isAvailable();
    try {
      ref.read(serverAvailableProvider.notifier).state = available;
      final pending = await _repo.getPendingSyncItems();
      ref.read(pendingSyncCountProvider.notifier).state = pending.length;

      final autoSyncEnabled = ref.read(autoSyncEnabledProvider);
      if (available && autoSyncEnabled) {
        await _syncService.trySyncPending();
        final currentFarmerId = ref.read(currentFarmerIdProvider);
        if (currentFarmerId != null) {
          await fetchApprovalsForFarmer(currentFarmerId);
        }
        final pending2 = await _repo.getPendingSyncItems();
        ref.read(pendingSyncCountProvider.notifier).state = pending2.length;
      }
    } catch (_) {}
  }

  Future<void> runImmediateSync() async {
    await _tick();
  }

  Future<void> fetchApprovalsForFarmer(int farmerId) async {
    final approvals = await _remote.fetchApprovalsForFarmer(farmerId);
    if (approvals.isEmpty) return;

    final allCommitments = await _repo.getAllCommitments();
    final byServerId = {for (final c in allCommitments) if (c.serverId != null) c.serverId!: c};

    for (final a in approvals) {
      final commitmentServerId = a['commitment_server_id'] ?? a['commitment_id'] ?? a['id'];
      Commitment? local = commitmentServerId != null ? byServerId[commitmentServerId.toString()] : null;

      if (local == null) {
        final approvalOrderServerId = a['order_server_id']?.toString();
        final approvalFarmerId = a['farmer_id'] is int ? a['farmer_id'] as int : int.tryParse(a['farmer_id']?.toString() ?? '');
        final approvalQuantity = a['quantity_offered'] is num ? (a['quantity_offered'] as num).toDouble() : double.tryParse(a['quantity_offered']?.toString() ?? '');

        final candidates = allCommitments.where((c) {
          if (c.serverId != null) return false;
          if (approvalOrderServerId != null && c.orderServerId != approvalOrderServerId) return false;
          if (approvalFarmerId != null && c.farmerId != approvalFarmerId) return false;
          if (approvalQuantity != null && c.quantityOffered != approvalQuantity) return false;
          return true;
        });
        if (candidates.isNotEmpty) {
          local = candidates.first;
        }
      }

      if (local != null) {
        final updated = local.copyWith(
          serverId: local.serverId ?? commitmentServerId?.toString(),
          status: 'APPROVED',
          approvedAt: a['approved_at']?.toString(),
          syncStatus: 'SYNCED',
        );
        await _repo.updateCommitment(updated);
      }
    }
    // refresh counts
    final pending = await _repo.getPendingSyncItems();
    ref.read(pendingSyncCountProvider.notifier).state = pending.length;
  }

  void dispose() {
    _timer?.cancel();
  }
}
