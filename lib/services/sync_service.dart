import 'dart:convert';

import 'package:farm_gate_app/repositories/commitment_repository.dart';
import 'package:farm_gate_app/services/remote_server_service.dart';

class SyncService {
  final CommitmentRepository _repo = CommitmentRepository();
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
