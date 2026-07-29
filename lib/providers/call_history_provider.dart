import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:farm_gate_app/models/call_history.dart';
import 'package:farm_gate_app/models/farmer_preferences.dart';
import 'package:farm_gate_app/repositories/call_history_repository.dart';
import 'package:farm_gate_app/providers/providers.dart';

// Farmer preferences provider
final farmerPreferencesProvider = FutureProvider<FarmerPreferences?>((ref) async {
  final farmerId = ref.watch(currentFarmerIdProvider);
  if (farmerId == null) return null;
  
  final repo = FarmerPreferencesRepository();
  return await repo.getPreferences(farmerId);
});

// Provider to update farmer preferences
final farmerPreferencesNotifierProvider = 
    StateNotifierProvider<FarmerPreferencesNotifier, FarmerPreferences?>((ref) {
  return FarmerPreferencesNotifier(ref);
});

class FarmerPreferencesNotifier extends StateNotifier<FarmerPreferences?> {
  final Ref _ref;
  
  FarmerPreferencesNotifier(this._ref) : super(null) {
    _initializePreferences();
  }

  Future<void> _initializePreferences() async {
    final farmerId = _ref.read(currentFarmerIdProvider);
    if (farmerId == null) return;

    final repo = FarmerPreferencesRepository();
    final prefs = await repo.getPreferences(farmerId);
    state = prefs;
  }

  Future<void> updatePreferences(FarmerPreferences preferences) async {
    final repo = FarmerPreferencesRepository();
    await repo.updatePreferences(preferences);
    state = preferences;
  }

  Future<void> toggleSoundAlerts() async {
    if (state == null) return;
    final updated = state!.copyWith(enableSoundAlerts: !state!.enableSoundAlerts);
    await updatePreferences(updated);
  }

  Future<void> toggleVibrationAlerts() async {
    if (state == null) return;
    final updated = state!.copyWith(enableVibrationAlerts: !state!.enableVibrationAlerts);
    await updatePreferences(updated);
  }

  Future<void> toggleAutoAccept() async {
    if (state == null) return;
    final updated = state!.copyWith(enableAutoAccept: !state!.enableAutoAccept);
    await updatePreferences(updated);
  }

  Future<void> setAutoAcceptProducts(List<String> products) async {
    if (state == null) return;
    final updated = state!.copyWith(autoAcceptProductTypes: products);
    await updatePreferences(updated);
  }

  Future<void> setCallTimeout(int seconds) async {
    if (state == null) return;
    final updated = state!.copyWith(callTimeoutSeconds: seconds);
    await updatePreferences(updated);
  }
}

// Call history provider
final callHistoryProvider = FutureProvider<List<CallHistory>?>((ref) async {
  final farmerId = ref.watch(currentFarmerIdProvider);
  if (farmerId == null) return null;

  final repo = CallHistoryRepository();
  return await repo.getCallHistoryByFarmerId(farmerId);
});

// Analytics provider
final callAnalyticsProvider = FutureProvider<CallAnalytics?>((ref) async {
  final farmerId = ref.watch(currentFarmerIdProvider);
  if (farmerId == null) return null;

  final repo = CallHistoryRepository();
  return await repo.getAnalyticsByFarmerId(farmerId);
});
