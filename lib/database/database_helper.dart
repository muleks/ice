// database/database_helper.dart
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  factory DatabaseHelper() => _instance;
  DatabaseHelper._internal();

  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    String path = join(await getDatabasesPath(), 'farmer_app.db');
    final db = await openDatabase(
      path,
      version: 6,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
    await _ensureLegacyColumns(db);
    return db;
  }

  Future<void> _ensureLegacyColumns(Database db) async {
    final farmerColumns = await _getTableColumns(db, 'farmers');
    final commitmentColumns = await _getTableColumns(db, 'commitments');

    final farmerColumnAdds = {
      'role': "TEXT DEFAULT 'FARMER'",
      'password_hash': 'TEXT',
      'email': 'TEXT',
      'address': 'TEXT',
    };

    final commitmentColumnAdds = {
      'order_server_id': 'TEXT',
      'farmer_server_id': 'TEXT',
      'farmer_name': 'TEXT',
      'farmer_phone': 'TEXT',
      'farmer_national_id': 'TEXT',
    };

    for (final entry in farmerColumnAdds.entries) {
      if (!farmerColumns.contains(entry.key)) {
        try {
          await db.execute('ALTER TABLE farmers ADD COLUMN ${entry.key} ${entry.value}');
        } catch (_) {
          // ignore if another process already added it
        }
      }
    }

    for (final entry in commitmentColumnAdds.entries) {
      if (!commitmentColumns.contains(entry.key)) {
        try {
          await db.execute('ALTER TABLE commitments ADD COLUMN ${entry.key} ${entry.value}');
        } catch (_) {
          // ignore if another process already added it
        }
      }
    }
  }

  Future<Set<String>> _getTableColumns(Database db, String tableName) async {
    final rows = await db.rawQuery("PRAGMA table_info('$tableName')");
    return rows
        .map((row) => row['name']?.toString())
        .whereType<String>()
        .toSet();
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      try {
        await db.execute("ALTER TABLE farmers ADD COLUMN role TEXT DEFAULT 'FARMER'");
      } catch (_) {
        // Column may already exist.
      }
      try {
        await db.execute('ALTER TABLE farmers ADD COLUMN password_hash TEXT');
      } catch (_) {
        // Column may already exist.
      }
    }

    try {
      await db.execute("ALTER TABLE commitments ADD COLUMN order_server_id TEXT");
    } catch (_) {
      // Column may already exist.
    }

    try {
      await db.execute("ALTER TABLE commitments ADD COLUMN farmer_server_id TEXT");
    } catch (_) {
      // Column may already exist.
    }

    try {
      await db.execute("ALTER TABLE commitments ADD COLUMN farmer_name TEXT");
    } catch (_) {
      // Column may already exist.
    }

    try {
      await db.execute("ALTER TABLE commitments ADD COLUMN farmer_phone TEXT");
    } catch (_) {
      // Column may already exist.
    }

    try {
      await db.execute("ALTER TABLE commitments ADD COLUMN farmer_national_id TEXT");
    } catch (_) {
      // Column may already exist.
    }

    // Version 4: Add call_history and farmer_preferences tables
    if (oldVersion < 4) {
      try {
        await db.execute('''
          CREATE TABLE call_history (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            farmer_id INTEGER NOT NULL,
            order_id INTEGER NOT NULL,
            order_server_id TEXT,
            product_type TEXT NOT NULL,
            quantity REAL NOT NULL,
            status TEXT NOT NULL,
            received_at TEXT NOT NULL,
            responded_at TEXT,
            response_time_seconds INTEGER
          )
        ''');
      } catch (_) {
        // Table may already exist.
      }

      try {
        await db.execute('''
          CREATE TABLE farmer_preferences (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            farmer_id INTEGER NOT NULL UNIQUE,
            enable_sound_alerts INTEGER DEFAULT 1,
            enable_vibration_alerts INTEGER DEFAULT 1,
            auto_accept_products TEXT,
            call_timeout_seconds INTEGER DEFAULT 60,
            enable_auto_accept INTEGER DEFAULT 0
          )
        ''');
      } catch (_) {
        // Table may already exist.
      }
    }

    // Version 5: Add delivery_requests table for local cache and offline persistence
    if (oldVersion < 5) {
      try {
        await db.execute('''
          CREATE TABLE delivery_requests (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            server_id TEXT,
            client_request_id TEXT UNIQUE,
            order_number TEXT,
            farmer_id INTEGER NOT NULL,
            farmer_name TEXT,
            product_name TEXT NOT NULL,
            product_id TEXT NOT NULL,
            requested_quantity REAL NOT NULL,
            delivered_quantity REAL DEFAULT 0,
            unit TEXT NOT NULL,
            price_per_unit REAL,
            currency TEXT,
            hs_code TEXT,
            status TEXT,
            notes TEXT,
            rejection_reason TEXT,
            delivery_address TEXT,
            contact_phone TEXT,
            metadata TEXT,
            is_synced INTEGER DEFAULT 0,
            synced_at TEXT,
            created_at TEXT,
            updated_at TEXT,
            FOREIGN KEY (farmer_id) REFERENCES farmers (id) ON DELETE CASCADE
          )
        ''');
      } catch (_) {
        // Table may already exist.
      }
    }

    if (oldVersion < 6) {
      try {
        await db.execute("ALTER TABLE farmers ADD COLUMN email TEXT");
      } catch (_) {}
      try {
        await db.execute("ALTER TABLE farmers ADD COLUMN address TEXT");
      } catch (_) {}
    }
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE farmers (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        server_id TEXT,
        name TEXT NOT NULL,
        phone TEXT NOT NULL,
        national_id TEXT NOT NULL,        email TEXT,
        address TEXT,        gps_latitude REAL,
        gps_longitude REAL,
        efris_code TEXT,
        role TEXT DEFAULT 'FARMER',
        password_hash TEXT,
        status TEXT,
        sync_status TEXT,
        created_at TEXT,
        updated_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE products (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        server_id TEXT,
        farmer_id INTEGER NOT NULL,
        crop_name TEXT NOT NULL,
        quantity REAL NOT NULL,
        unit TEXT DEFAULT 'KG',
        photos_local_paths TEXT,
        efris_registered INTEGER DEFAULT 0,
        sync_status TEXT,
        created_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE orders (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        server_id TEXT NOT NULL,
        product_type TEXT NOT NULL,
        total_needed REAL NOT NULL,
        approved_quantity REAL DEFAULT 0,
        deadline TEXT,
        status TEXT,
        created_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE commitments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        server_id TEXT,
        order_server_id TEXT,
        order_id INTEGER NOT NULL,
        farmer_id INTEGER NOT NULL,
        quantity_offered REAL NOT NULL,
        status TEXT,
        qr_code_data TEXT,
        sync_status TEXT,
        committed_at TEXT,
        approved_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE sync_queue (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        action_type TEXT NOT NULL,
        payload TEXT NOT NULL,
        retry_count INTEGER DEFAULT 0,
        status TEXT,
        error_message TEXT,
        created_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE delivery_requests (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        server_id TEXT,
        client_request_id TEXT UNIQUE,
        order_number TEXT,
        farmer_id INTEGER NOT NULL,
        farmer_name TEXT,
        product_name TEXT NOT NULL,
        product_id TEXT NOT NULL,
        requested_quantity REAL NOT NULL,
        delivered_quantity REAL DEFAULT 0,
        unit TEXT NOT NULL,
        price_per_unit REAL,
        currency TEXT,
        hs_code TEXT,
        status TEXT,
        notes TEXT,
        rejection_reason TEXT,
        delivery_address TEXT,
        contact_phone TEXT,
        metadata TEXT,
        is_synced INTEGER DEFAULT 0,
        synced_at TEXT,
        created_at TEXT,
        updated_at TEXT,
        FOREIGN KEY (farmer_id) REFERENCES farmers (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE call_history (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        farmer_id INTEGER NOT NULL,
        order_id INTEGER NOT NULL,
        order_server_id TEXT,
        product_type TEXT NOT NULL,
        quantity REAL NOT NULL,
        status TEXT NOT NULL,
        received_at TEXT NOT NULL,
        responded_at TEXT,
        response_time_seconds INTEGER
      )
    ''');

    await db.execute('''
      CREATE TABLE farmer_preferences (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        farmer_id INTEGER NOT NULL UNIQUE,
        enable_sound_alerts INTEGER DEFAULT 1,
        enable_vibration_alerts INTEGER DEFAULT 1,
        auto_accept_products TEXT,
        call_timeout_seconds INTEGER DEFAULT 60,
        enable_auto_accept INTEGER DEFAULT 0
      )
    ''');
  }

  // CRUD Operations
  
  Future<int> insert(String table, Map<String, dynamic> data) async {
    Database db = await database;
    return await db.insert(table, data);
  }

  Future<List<Map<String, dynamic>>> queryAll(String table) async {
    Database db = await database;
    return await db.query(table);
  }

  Future<List<Map<String, dynamic>>> query(
    String table, {
    String? where,
    List<dynamic>? whereArgs,
    String? orderBy,
    int? limit,
  }) async {
    Database db = await database;
    return await db.query(
      table,
      where: where,
      whereArgs: whereArgs,
      orderBy: orderBy,
      limit: limit,
    );
  }

  Future<int> update(
    String table,
    Map<String, dynamic> data, {
    String? where,
    List<dynamic>? whereArgs,
  }) async {
    Database db = await database;
    return await db.update(
      table,
      data,
      where: where,
      whereArgs: whereArgs,
    );
  }

  Future<int> delete(
    String table, {
    String? where,
    List<dynamic>? whereArgs,
  }) async {
    Database db = await database;
    return await db.delete(
      table,
      where: where,
      whereArgs: whereArgs,
    );
  }

  Future<void> close() async {
    Database db = await database;
    await db.close();
  }
}
