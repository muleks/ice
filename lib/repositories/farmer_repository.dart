import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:farm_gate_app/database/database_helper.dart';
import 'package:farm_gate_app/models/farmer.dart';

class FarmerRepository {
  final DatabaseHelper _dbHelper = DatabaseHelper();

  Future<int> insertFarmer(Farmer farmer) async {
    return await _dbHelper.insert('farmers', {
      'server_id': farmer.serverId,
      'name': farmer.name,
      'phone': farmer.phone,
      'national_id': farmer.nationalId,
      'email': farmer.email,
      'address': farmer.address,
      'gps_latitude': farmer.gpsLatitude,
      'gps_longitude': farmer.gpsLongitude,
      'efris_code': farmer.efrisCode,
      'role': farmer.role,
      'password_hash': farmer.passwordHash,
      'status': farmer.status,
      'sync_status': farmer.syncStatus,
      'created_at': farmer.createdAt.toIso8601String(),
      'updated_at': farmer.updatedAt?.toIso8601String(),
    });
  }

  Future<List<Farmer>> getAllFarmers() async {
    final data = await _dbHelper.queryAll('farmers');
    return data.map((json) => _farmerFromMap(json)).toList();
  }

  Future<Farmer?> getFarmerById(int id) async {
    final data = await _dbHelper.query(
      'farmers',
      where: 'id = ?',
      whereArgs: [id],
    );
    if (data.isNotEmpty) {
      return _farmerFromMap(data.first);
    }
    return null;
  }

  Future<Farmer?> getFarmerByPhone(String phone) async {
    final data = await _dbHelper.query(
      'farmers',
      where: 'phone = ?',
      whereArgs: [phone],
    );
    if (data.isNotEmpty) {
      return _farmerFromMap(data.first);
    }
    return null;
  }

  Future<int> updateFarmer(Farmer farmer) async {
    return await _dbHelper.update(
      'farmers',
      {
        'server_id': farmer.serverId,
        'name': farmer.name,
        'phone': farmer.phone,
        'national_id': farmer.nationalId,
        'email': farmer.email,
        'address': farmer.address,
        'gps_latitude': farmer.gpsLatitude,
        'gps_longitude': farmer.gpsLongitude,
        'efris_code': farmer.efrisCode,
        'role': farmer.role,
        'password_hash': farmer.passwordHash,
        'status': farmer.status,
        'sync_status': farmer.syncStatus,
        'created_at': farmer.createdAt.toIso8601String(),
        'updated_at': farmer.updatedAt?.toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [farmer.id],
    );
  }

  Future<int> deleteFarmer(int id) async {
    return await _dbHelper.delete(
      'farmers',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> updateSyncStatus(int id, String status) async {
    await _dbHelper.update(
      'farmers',
      {'sync_status': status},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> queueForSync(String actionType, Map<String, dynamic> payload) async {
    await _dbHelper.insert('sync_queue', {
      'action_type': actionType,
      'payload': jsonEncode(payload),
      'status': 'PENDING',
      'retry_count': 0,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<Farmer> saveFarmer(Farmer farmer, {bool queueSync = true}) async {
    final id = await insertFarmer(farmer);
    if (queueSync) {
      await queueForSync('CREATE_FARMER', farmer.toJson());
    }
    return farmer.copyWith(id: id);
  }

  Future<Farmer> upsertFarmer(Farmer farmer) async {
    final existing = await getFarmerByPhone(farmer.phone);
    if (existing != null) {
      final merged = existing.copyWith(
        serverId: farmer.serverId ?? existing.serverId,
        name: farmer.name.isNotEmpty ? farmer.name : existing.name,
        nationalId: farmer.nationalId.isNotEmpty ? farmer.nationalId : existing.nationalId,
        gpsLatitude: farmer.gpsLatitude ?? existing.gpsLatitude,
        gpsLongitude: farmer.gpsLongitude ?? existing.gpsLongitude,
        efrisCode: farmer.efrisCode ?? existing.efrisCode,
        role: farmer.role.isNotEmpty ? farmer.role : existing.role,
        passwordHash: farmer.passwordHash ?? existing.passwordHash,
        status: farmer.status.isNotEmpty ? farmer.status : existing.status,
        syncStatus: farmer.syncStatus.isNotEmpty ? farmer.syncStatus : existing.syncStatus,
        updatedAt: DateTime.now(),
      );
      await updateFarmer(merged);
      return merged;
    }
    return await saveFarmer(farmer);
  }

  Future<Farmer?> getFarmerByPhoneAndPassword(String phone, String password) async {
    final hash = hashPassword(password);
    final data = await _dbHelper.query(
      'farmers',
      where: 'phone = ? AND password_hash = ?',
      whereArgs: [phone, hash],
    );
    if (data.isNotEmpty) {
      return _farmerFromMap(data.first);
    }
    return null;
  }

  String hashPassword(String password) {
    return sha256.convert(utf8.encode(password)).toString();
  }

  Farmer _farmerFromMap(Map<String, dynamic> map) {
    return Farmer(
      id: map['id'],
      serverId: map['server_id'],
      name: map['name'] ?? '',
      phone: map['phone'] ?? '',
      nationalId: map['national_id'] ?? '',
      email: map['email'],
      address: map['address'],
      gpsLatitude: map['gps_latitude']?.toDouble(),
      gpsLongitude: map['gps_longitude']?.toDouble(),
      efrisCode: map['efris_code'],
      role: map['role'] ?? 'FARMER',
      passwordHash: map['password_hash'],
      status: map['status'] ?? 'PENDING',
      syncStatus: map['sync_status'] ?? 'PENDING',
      createdAt: map['created_at'] != null 
          ? DateTime.parse(map['created_at']) 
          : DateTime.now(),
      updatedAt: map['updated_at'] != null 
          ? DateTime.parse(map['updated_at']) 
          : null,
    );
  }
}