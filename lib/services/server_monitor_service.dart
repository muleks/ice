import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:farm_gate_app/services/remote_server_service.dart';
import 'package:farm_gate_app/providers/providers.dart';
import 'package:farm_gate_app/viewmodels/order_viewmodel.dart';
import 'package:farm_gate_app/viewmodels/commitment_viewmodel.dart';
import 'package:farm_gate_app/viewmodels/product_viewmodel.dart';

Timer? _monitorTimer;

/// Starts a periodic server availability monitor that updates
/// `serverAvailableProvider` and `syncStatusProvider`.
void startServerMonitor(BuildContext context, {Duration interval = const Duration(seconds: 10)}) {
  if (_monitorTimer != null) return; // already running
  final container = ProviderScope.containerOf(context);
  final remote = RemoteServerService();

  Future<void> check() async {
    try {
      final available = await remote.isAvailable();
      container.read(serverAvailableProvider.notifier).state = available;
      container.read(syncStatusProvider.notifier).state = available ? SyncStatus.online : SyncStatus.offline;
      try {
        final base = await remote.getBaseUrl();
        container.read(serverBaseUrlProvider.notifier).state = base;
      } catch (_) {}

      // Trigger initial loads for core viewmodels so UI shows counts
      final currentFarmerId = container.read(currentFarmerIdProvider);
      container.read(orderViewModelProvider.notifier).loadOrders();
      container.read(commitmentViewModelProvider.notifier).loadCommitments(farmerId: currentFarmerId);
      container.read(productViewModelProvider.notifier).loadProducts(farmerId: currentFarmerId);
    } catch (_) {
      container.read(serverAvailableProvider.notifier).state = false;
      container.read(syncStatusProvider.notifier).state = SyncStatus.offline;
    }
  }

  // initial check
  check();
  _monitorTimer = Timer.periodic(interval, (_) => check());
}

void stopServerMonitor() {
  _monitorTimer?.cancel();
  _monitorTimer = null;
}
