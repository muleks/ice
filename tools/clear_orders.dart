import 'dart:io';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> main() async {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  final dbPath = join(await getDatabasesPath(), 'farmer_app.db');
  final db = await openDatabase(dbPath);

  final before = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM orders')) ?? 0;
  await db.delete('orders');
  final after = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM orders')) ?? 0;

  stdout.writeln('Cleared $before orders from $dbPath. Remaining orders: $after');
  await db.close();
}
