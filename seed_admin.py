import sqlite3
from pathlib import Path
import hashlib

path = Path(r'D:\MULEKS\icemark_farmgate\farm_gate_app\.dart_tool\sqflite_common_ffi\databases\farmer_app.db')
conn = sqlite3.connect(path)
cur = conn.cursor()
cols = [r[1] for r in cur.execute('PRAGMA table_info(farmers);')]
print('FARMER_COLS', cols)
added = False
if 'role' not in cols:
    cur.execute("ALTER TABLE farmers ADD COLUMN role TEXT DEFAULT 'FARMER'")
    print('added role column')
    added = True
if 'password_hash' not in cols:
    cur.execute("ALTER TABLE farmers ADD COLUMN password_hash TEXT")
    print('added password_hash column')
    added = True
if added:
    conn.commit()

cur.execute('SELECT id FROM farmers WHERE phone=?', ('0705488764',))
if cur.fetchone() is None:
    pw = hashlib.sha256(b'admin123').hexdigest()
    cur.execute(
        'INSERT INTO farmers(server_id,name,phone,national_id,role,password_hash,status,sync_status,created_at) VALUES(?,?,?,?,?,?,?,?,?)',
        ('ADMIN-00001', 'Administrator', '0705488764', 'ADMIN0000', 'ADMIN', pw, 'ACTIVE', 'SYNCED', '2026-07-08T00:00:00Z')
    )
    conn.commit()
    print('inserted admin user')
else:
    print('admin already exists')

cur.execute('SELECT id,name,phone,national_id,role,status FROM farmers WHERE phone=?', ('0705488764',))
print(cur.fetchall())
conn.close()