import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:farm_gate_app/database/database_helper.dart';
import 'package:farm_gate_app/models/farmer.dart';
import 'package:farm_gate_app/models/product.dart';

class SampleData {
  static List<Product> getSampleProducts() {
    return [
      Product(
        farmerId: 1,
        cropName: 'Maize',
        quantity: 500,
        unit: 'KG',
        photosLocalPaths: const [],
        createdAt: DateTime.now().subtract(const Duration(days: 1)),
      ),
      Product(
        farmerId: 1,
        cropName: 'Beans',
        quantity: 250,
        unit: 'KG',
        photosLocalPaths: const [],
        createdAt: DateTime.now().subtract(const Duration(days: 2)),
      ),
      Product(
        farmerId: 1,
        cropName: 'Cassava',
        quantity: 180,
        unit: 'BAG',
        photosLocalPaths: const [],
        createdAt: DateTime.now().subtract(const Duration(days: 3)),
      ),
    ];
  }

  /// Loads seed data such as the admin user.
  static Future<void> loadSampleOrders() async {
    try {
      final dbHelper = DatabaseHelper();
      final db = await dbHelper.database;

      final columns = await db.rawQuery('PRAGMA table_info(farmers)');
      final columnNames = columns.map((column) => column['name'] as String?).whereType<String>().toSet();

      if (!columnNames.contains('role')) {
        await db.execute("ALTER TABLE farmers ADD COLUMN role TEXT DEFAULT 'FARMER'");
      }
      if (!columnNames.contains('password_hash')) {
        await db.execute('ALTER TABLE farmers ADD COLUMN password_hash TEXT');
      }

      final existingAdmins = await db.query(
        'farmers',
        where: 'role = ?',
        whereArgs: ['ADMIN'],
      );

      if (existingAdmins.isEmpty) {
        final adminPasswordHash = sha256.convert(utf8.encode('admin123')).toString();
        final adminFarmer = Farmer(
          name: 'Administrator',
          phone: '0705488764',
          nationalId: 'ADMIN0000',
          role: 'ADMIN',
          passwordHash: adminPasswordHash,
          status: 'ACTIVE',
          syncStatus: 'SYNCED',
          createdAt: DateTime.now(),
        );
        await dbHelper.insert('farmers', adminFarmer.toJson());
      }
    } catch (error) {
      // If the schema is missing or another issue occurs, do not block app startup.
      // The admin seed is best-effort and will be retried on the next launch.
      // ignore: avoid_print
      print('SampleData.loadSampleOrders error: $error');
    }
  }
}
