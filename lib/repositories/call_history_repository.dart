import 'package:farm_gate_app/models/call_history.dart';
import 'package:farm_gate_app/models/farmer_preferences.dart';
import 'package:farm_gate_app/database/database_helper.dart';

class CallHistoryRepository {
  final DatabaseHelper _dbHelper = DatabaseHelper();

  Future<int> insertCallHistory(CallHistory history) async {
    final db = await _dbHelper.database;
    return await db.insert('call_history', history.toMap());
  }

  Future<List<CallHistory>> getCallHistoryByFarmerId(int farmerId, {int limit = 50}) async {
    final db = await _dbHelper.database;
    final maps = await db.query(
      'call_history',
      where: 'farmer_id = ?',
      whereArgs: [farmerId],
      orderBy: 'received_at DESC',
      limit: limit,
    );
    return List.generate(maps.length, (i) => CallHistory.fromMap(maps[i]));
  }

  Future<CallAnalytics> getAnalyticsByFarmerId(int farmerId) async {
    final db = await _dbHelper.database;
    
    final allCalls = await db.query(
      'call_history',
      where: 'farmer_id = ?',
      whereArgs: [farmerId],
    );

    if (allCalls.isEmpty) {
      return CallAnalytics(
        farmerId: farmerId,
        totalCalls: 0,
        acceptedCalls: 0,
        rejectedCalls: 0,
        missedCalls: 0,
        timeoutCalls: 0,
        acceptanceRate: 0,
        averageResponseTime: 0,
      );
    }

    int accepted = 0;
    int rejected = 0;
    int missed = 0;
    int timeout = 0;
    int totalResponseTime = 0;
    int callsWithResponse = 0;

    for (final call in allCalls) {
      final status = call['status'] as String;
      switch (status) {
        case 'ACCEPTED':
          accepted++;
          break;
        case 'REJECTED':
          rejected++;
          break;
        case 'MISSED':
          missed++;
          break;
        case 'TIMEOUT':
          timeout++;
          break;
      }

      final responseTime = call['response_time_seconds'] as int?;
      if (responseTime != null) {
        totalResponseTime += responseTime;
        callsWithResponse++;
      }
    }

    final avgResponseTime = callsWithResponse > 0 ? (totalResponseTime / callsWithResponse).toInt() : 0;
    final acceptanceRate = allCalls.isNotEmpty ? (accepted / allCalls.length.toDouble()) * 100 : 0.0;

    return CallAnalytics(
      farmerId: farmerId,
      totalCalls: allCalls.length,
      acceptedCalls: accepted,
      rejectedCalls: rejected,
      missedCalls: missed,
      timeoutCalls: timeout,
      acceptanceRate: acceptanceRate,
      averageResponseTime: avgResponseTime,
    );
  }

  Future<void> deleteOldCallHistory(int farmerId, int daysOld) async {
    final db = await _dbHelper.database;
    final cutoffDate = DateTime.now().subtract(Duration(days: daysOld));
    await db.delete(
      'call_history',
      where: 'farmer_id = ? AND received_at < ?',
      whereArgs: [farmerId, cutoffDate.toIso8601String()],
    );
  }

  Future<void> clearAllCallHistory(int farmerId) async {
    final db = await _dbHelper.database;
    await db.delete(
      'call_history',
      where: 'farmer_id = ?',
      whereArgs: [farmerId],
    );
  }
}

class FarmerPreferencesRepository {
  final DatabaseHelper _dbHelper = DatabaseHelper();

  Future<FarmerPreferences> getPreferences(int farmerId) async {
    final db = await _dbHelper.database;
    final maps = await db.query(
      'farmer_preferences',
      where: 'farmer_id = ?',
      whereArgs: [farmerId],
    );

    if (maps.isEmpty) {
      // Create default preferences if they don't exist
      final defaultPrefs = FarmerPreferences(farmerId: farmerId);
      await insertPreferences(defaultPrefs);
      return defaultPrefs;
    }

    return FarmerPreferences.fromMap(maps.first);
  }

  Future<int> insertPreferences(FarmerPreferences preferences) async {
    final db = await _dbHelper.database;
    return await db.insert('farmer_preferences', preferences.toMap());
  }

  Future<int> updatePreferences(FarmerPreferences preferences) async {
    final db = await _dbHelper.database;
    return await db.update(
      'farmer_preferences',
      preferences.toMap(),
      where: 'farmer_id = ?',
      whereArgs: [preferences.farmerId],
    );
  }

  Future<void> upsertPreferences(FarmerPreferences preferences) async {
    final existing = await getPreferences(preferences.farmerId);
    if (existing.id != null) {
      await updatePreferences(preferences);
    } else {
      await insertPreferences(preferences);
    }
  }

  Future<void> deletePreferences(int farmerId) async {
    final db = await _dbHelper.database;
    await db.delete(
      'farmer_preferences',
      where: 'farmer_id = ?',
      whereArgs: [farmerId],
    );
  }
}
