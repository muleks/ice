import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:farm_gate_app/models/farmer.dart';
import 'package:farm_gate_app/repositories/farmer_repository.dart';

export 'package:farm_gate_app/providers/sync_provider.dart';

final currentFarmerIdProvider = StateProvider<int?>((ref) => null);
final currentFarmerProvider = FutureProvider<Farmer?>((ref) async {
  final farmerId = ref.watch(currentFarmerIdProvider);
  if (farmerId == null) return null;
  return await FarmerRepository().getFarmerById(farmerId);
});

final farmerNameProvider = Provider<String>((ref) {
  final currentFarmerAsync = ref.watch(currentFarmerProvider);
  return currentFarmerAsync.when(
    data: (farmer) => farmer?.name ?? 'Farmer',
    loading: () => 'Farmer',
    error: (_, __) => 'Farmer',
  );
});

final pendingSyncCountProvider = StateProvider<int>((ref) => 0);
final serverAvailableProvider = StateProvider<bool>((ref) => false);
final autoSyncEnabledProvider = StateProvider<bool>((ref) => true);
// The currently configured server base URL (may be null until discovered)
final serverBaseUrlProvider = StateProvider<String?>((ref) => null);