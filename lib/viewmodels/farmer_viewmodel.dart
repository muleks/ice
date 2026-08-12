import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:farm_gate_app/models/farmer.dart';
import 'package:farm_gate_app/repositories/farmer_repository.dart';

final farmerViewModelProvider = StateNotifierProvider<FarmerViewModel, Farmer?>((ref) {
  return FarmerViewModel();
});

class FarmerViewModel extends StateNotifier<Farmer?> {
  final FarmerRepository _repository = FarmerRepository();

  FarmerViewModel() : super(null);

  Future<void> loadFarmer(int id) async {
    try {
      final farmer = await _repository.getFarmerById(id);
      state = farmer;
    } catch (e) {
      state = null;
    }
  }

  Future<Farmer> registerFarmer(Farmer farmer, {bool queueSync = true}) async {
    try {
      final savedFarmer = await _repository.saveFarmer(farmer, queueSync: queueSync);
      state = savedFarmer;
      return savedFarmer;
    } catch (e) {
      rethrow;
    }
  }

  Future<void> updateFarmer(Farmer farmer) async {
    try {
      await _repository.updateFarmer(farmer);
      state = farmer;
    } catch (e) {
      rethrow;
    }
  }

  void logout() {
    state = null;
  }
}