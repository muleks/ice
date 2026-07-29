import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:farm_gate_app/models/commitment.dart';
import 'package:farm_gate_app/repositories/commitment_repository.dart';
import 'package:farm_gate_app/services/remote_server_service.dart';

class CommitmentViewModel extends StateNotifier<List<Commitment>> {
  CommitmentViewModel() : super([]);

  final CommitmentRepository _repo = CommitmentRepository();
  final RemoteServerService _remote = RemoteServerService();

  Future<void> loadCommitments({int? farmerId}) async {
    final localList = farmerId == null
        ? await _repo.getAllCommitments()
        : await _repo.getCommitmentsByFarmerId(farmerId);
    final available = await _remote.isAvailable();
    if (available) {
      final remoteList = await _remote.fetchCommitments();
      final filteredRemoteList = farmerId == null
          ? remoteList
          : remoteList.where((c) => c.farmerId == farmerId).toList();
      // merge remote results into local DB and keep any local-only pending commitments visible.
      final byServer = {for (final c in localList) if (c.serverId != null) c.serverId!: c};
      for (final rc in filteredRemoteList) {
        Commitment? localMatch = rc.serverId != null ? byServer[rc.serverId!] : null;
        if (localMatch == null && rc.orderServerId != null) {
          final candidates = localList.where(
            (c) => c.serverId == null && c.orderServerId == rc.orderServerId && c.farmerId == rc.farmerId && c.quantityOffered == rc.quantityOffered,
          );
          if (candidates.isNotEmpty) {
            localMatch = candidates.first;
          }
        }
        if (localMatch != null) {
          final updated = rc.copyWith(id: localMatch.id);
          await _repo.updateCommitment(updated);
        } else {
          await _repo.insertCommitment(rc);
        }
      }

      final remoteServerIds = {for (final c in filteredRemoteList) if (c.serverId != null) c.serverId!};
      final pendingLocalOnly = localList.where((c) => c.serverId == null || !remoteServerIds.contains(c.serverId)).toList();
      state = [...filteredRemoteList, ...pendingLocalOnly]
        ..sort((a, b) => b.committedAt.compareTo(a.committedAt));
      return;
    }

    state = localList..sort((a, b) => b.committedAt.compareTo(a.committedAt));
  }

  Future<void> refresh({int? farmerId}) async => loadCommitments(farmerId: farmerId);
}

final commitmentViewModelProvider = StateNotifierProvider<CommitmentViewModel, List<Commitment>>((ref) => CommitmentViewModel());
