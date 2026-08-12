import 'dart:convert';

import 'package:farm_gate_app/models/farmer.dart';
import 'package:farm_gate_app/repositories/commitment_repository.dart';
import 'package:farm_gate_app/repositories/farmer_repository.dart';
import 'package:farm_gate_app/services/remote_server_service.dart';

class SyncService {
  final CommitmentRepository _repo = CommitmentRepository();
  final FarmerRepository _farmerRepo = FarmerRepository();
  final RemoteServerService _remote = RemoteServerService();

  /// Try to sync pending items in sync_queue with remote server.
  Future<void> trySyncPending() async {
    final available = await _remote.isAvailable();
    if (!available) return;

    final items = await _repo.getPendingSyncItems();
    for (final item in items) {
      final id = item['id'] as int;
      final action = item['action_type'] as String;
      final payload = jsonDecode(item['payload'] as String) as Map<String, dynamic>;
      bool ok = false;
      try {
        if (action == 'COMMITMENT_CREATE') {
          final response = await _remote.sendCommitmentFromPayload(payload);
          ok = response != null;
          if (ok) {
            final localCommitment = await _repo.findPendingCommitmentByPayload(payload);
            if (localCommitment != null) {
              final serverCommitmentId = response['id']?.toString() ?? response['server_id']?.toString();
              final updatedCommitment = localCommitment.copyWith(
                serverId: localCommitment.serverId ?? serverCommitmentId,
                syncStatus: 'SYNCED',
              );
              await _repo.updateCommitment(updatedCommitment);
            }
          }
        } else if (action == 'DELIVERY_REQUEST_CREATE') {
          final response = await _remote.sendDeliveryRequestFromPayload(payload);
          ok = response != null;
        } else if (action == 'CREATE_FARMER') {
          final remoteFarmer = await _remote.sendFarmerFromPayload(payload);
          ok = remoteFarmer != null;
          if (ok) {
            final localId = payload['id'] is int ? payload['id'] as int : int.tryParse(payload['id']?.toString() ?? '');
            Farmer? localFarmer;
            if (localId != null) {
              localFarmer = await _farmerRepo.getFarmerById(localId);
            }
            if (localFarmer == null && payload['phone'] != null) {
              localFarmer = await _farmerRepo.getFarmerByPhone(payload['phone'].toString());
            }
            if (localFarmer != null) {
              final updatedFarmer = localFarmer.copyWith(
                serverId: remoteFarmer.serverId,
                syncStatus: 'SYNCED',
                updatedAt: DateTime.now(),
              );
              await _farmerRepo.updateFarmer(updatedFarmer);
            }
          }
        } else {
          // unknown action - try generic sync endpoint
          ok = false;
        }
      } catch (_) {
        ok = false;
      }

      if (ok) {
        await _repo.updateSyncQueueStatus(id, 'SYNCED');
        await _repo.deleteSyncedItem(id);
      } else {
        // leave for retry
      }
    }
  }
}
