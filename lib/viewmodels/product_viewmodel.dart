import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:farm_gate_app/models/product.dart';
import 'package:farm_gate_app/repositories/product_repository.dart';
import 'package:farm_gate_app/services/remote_server_service.dart';

class ProductViewModel extends StateNotifier<List<Product>> {
  ProductViewModel() : super([]);

  final ProductRepository _repo = ProductRepository();
  final RemoteServerService _remote = RemoteServerService();

  Future<void> loadProducts({int? farmerId}) async {
    final available = await _remote.isAvailable();
    if (available) {
      final remoteData = await _remote.fetchProducts();
      final remoteList = remoteData.map((m) => Product.fromJson(m)).toList();
      final filteredRemoteList = farmerId == null
          ? remoteList
          : remoteList.where((p) => p.farmerId == farmerId).toList();
      // merge into local
      final local = farmerId == null
          ? await _repo.getAllProducts()
          : await _repo.getProductsForFarmer(farmerId);
      final byServer = {for (final p in local) if (p.serverId != null) p.serverId!: p};
      for (final rp in filteredRemoteList) {
        final localMatch = rp.serverId != null ? byServer[rp.serverId!] : null;
        if (localMatch != null) {
          final updated = rp.copyWith(id: localMatch.id);
          await _repo.updateProduct(updated);
        } else {
          await _repo.insertProduct(rp);
        }
      }
      state = filteredRemoteList;
      return;
    }

    final localList = farmerId == null
        ? await _repo.getAllProducts()
        : await _repo.getProductsForFarmer(farmerId);
    state = localList;
  }

  Future<void> refresh({int? farmerId}) async => loadProducts(farmerId: farmerId);
}

final productViewModelProvider = StateNotifierProvider<ProductViewModel, List<Product>>((ref) => ProductViewModel());
