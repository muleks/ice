import sqlite3

DB_PATH = r'D:\MULEKS\icemark_farmgate\farm_gate_app\.dart_tool\sqflite_common_ffi\databases\farmer_app.db'
TABLES = ['products', 'orders', 'commitments', 'sync_queue', 'farmers']

con = sqlite3.connect(DB_PATH)
cur = con.cursor()
for table in TABLES:
    try:
        before = cur.execute(f'SELECT COUNT(*) FROM {table}').fetchone()[0]
        cur.execute(f'DELETE FROM {table}')
        con.commit()
        print(f'{table}: cleared {before} rows')
    except Exception as e:
        print(f'{table}: skipped ({e})')
con.close()
