import 'package:sqflite/sqflite.dart';

class DatabaseSchema {
  static Future<void> createTables(Database db) async {
    // Farmers Table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS farmers (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        server_id TEXT,
        name TEXT NOT NULL,
        phone TEXT NOT NULL,
        national_id TEXT NOT NULL,        email TEXT,
        address TEXT,        gps_latitude REAL,
        gps_longitude REAL,
        efris_code TEXT,
        status TEXT, -- PENDING, VERIFIED, FAILED
        sync_status TEXT, -- PENDING, SYNCED, ERROR
        created_at TEXT,
        updated_at TEXT
      )
    ''');

    // Products Table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS products (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        server_id TEXT,
        farmer_id INTEGER NOT NULL,
        crop_name TEXT NOT NULL,
        quantity REAL NOT NULL,
        unit TEXT DEFAULT 'KG',
        photos_local_paths TEXT, -- JSON array
        efris_registered INTEGER DEFAULT 0,
        sync_status TEXT, -- PENDING, SYNCED, ERROR
        created_at TEXT,
        FOREIGN KEY (farmer_id) REFERENCES farmers (id) ON DELETE CASCADE
      )
    ''');

    // Orders Table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS orders (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        server_id TEXT NOT NULL,
        product_type TEXT NOT NULL,
        total_needed REAL NOT NULL,
        approved_quantity REAL DEFAULT 0,
        deadline TEXT,
        status TEXT, -- OPEN, CLOSED, EXPIRED
        created_at TEXT
      )
    ''');

    // Commitments Table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS commitments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        server_id TEXT,
        order_server_id TEXT,
        farmer_server_id TEXT,
        order_id INTEGER NOT NULL,
        farmer_id INTEGER NOT NULL,
        farmer_name TEXT,
        farmer_phone TEXT,
        farmer_national_id TEXT,
        quantity_offered REAL NOT NULL,
        status TEXT, -- PENDING, APPROVED, REJECTED, DELIVERED
        qr_code_data TEXT,
        sync_status TEXT, -- PENDING, SYNCED, ERROR
        committed_at TEXT,
        approved_at TEXT,
        FOREIGN KEY (order_id) REFERENCES orders (id) ON DELETE CASCADE,
        FOREIGN KEY (farmer_id) REFERENCES farmers (id) ON DELETE CASCADE
      )
    ''');

    // Sync Queue Table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS sync_queue (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        action_type TEXT NOT NULL, -- CREATE_FARMER, CREATE_PRODUCT, CREATE_COMMITMENT
        payload TEXT NOT NULL, -- JSON payload
        retry_count INTEGER DEFAULT 0,
        status TEXT, -- PENDING, PROCESSING, COMPLETED, FAILED
        error_message TEXT,
        created_at TEXT
      )
    ''');
  }

  // Helper method to drop all tables (useful for testing)
  static Future<void> dropAllTables(Database db) async {
    await db.execute('DROP TABLE IF EXISTS sync_queue');
    await db.execute('DROP TABLE IF EXISTS commitments');
    await db.execute('DROP TABLE IF EXISTS orders');
    await db.execute('DROP TABLE IF EXISTS products');
    await db.execute('DROP TABLE IF EXISTS farmers');
  }

  // Helper method to get table names
  static List<String> getTableNames() {
    return ['farmers', 'products', 'orders', 'commitments', 'sync_queue'];
  }
}
