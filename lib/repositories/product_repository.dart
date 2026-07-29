import 'package:farm_gate_app/database/database_helper.dart';
import 'package:farm_gate_app/models/product.dart';

class ProductRepository {
  final DatabaseHelper _dbHelper = DatabaseHelper();

  Future<int> insertProduct(Product product) async {
    return await _dbHelper.insert('products', product.toMap());
  }

  Future<List<Product>> getAllProducts() async {
    final data = await _dbHelper.queryAll('products');
    return data.map((map) => Product.fromMap(map)).toList();
  }

  Future<List<Product>> getProductsForFarmer(int farmerId) async {
    final data = await _dbHelper.query(
      'products',
      where: 'farmer_id = ?',
      whereArgs: [farmerId],
    );
    return data.map((map) => Product.fromMap(map)).toList();
  }

  Future<Product?> getProductById(int id) async {
    final data = await _dbHelper.query(
      'products',
      where: 'id = ?',
      whereArgs: [id],
    );
    if (data.isNotEmpty) {
      return Product.fromMap(data.first);
    }
    return null;
  }

  Future<int> updateProduct(Product product) async {
    return await _dbHelper.update(
      'products',
      product.toMap(),
      where: 'id = ?',
      whereArgs: [product.id],
    );
  }

  Future<int> deleteProduct(int id) async {
    return await _dbHelper.delete(
      'products',
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}
