import sqlite3
from pathlib import Path
import hashlib

paths = [
    Path(r'D:\MULEKS\icemark_farmgate\farm_gate_app\.dart_tool\sqflite_common_ffi\databases\farmer_app.db'),
    Path(r'D:\MULEKS\icemark_farmgate\farm_gate_app\build\windows\x64\runner\Debug\.dart_tool\sqflite_common_ffi\databases\farmer_app.db')
]

for p in paths:
    print('DB:', p)
    if not p.exists():
        print(' MISSING')
        continue
    conn = sqlite3.connect(str(p))
    cur = conn.cursor()
    cols = [r[1] for r in cur.execute('PRAGMA table_info(farmers);')]
    print(' COLS', cols)
    if 'role' not in cols:
        cur.execute("ALTER TABLE farmers ADD COLUMN role TEXT DEFAULT 'FARMER'")
        print(' added role')
    if 'password_hash' not in cols:
        cur.execute("ALTER TABLE farmers ADD COLUMN password_hash TEXT")
        print(' added password_hash')
    conn.commit()
    cur.execute('SELECT id FROM farmers WHERE phone=?', ('0705488764',))
    if cur.fetchone() is None:
        pw = hashlib.sha256(b'admin123').hexdigest()
        cur.execute(
            'INSERT INTO farmers(server_id,name,phone,national_id,role,password_hash,status,sync_status,created_at) VALUES(?,?,?,?,?,?,?,?,?)',
            ('ADMIN-00001', 'Administrator', '0705488764', 'ADMIN0000', 'ADMIN', pw, 'ACTIVE', 'SYNCED', '2026-07-08T00:00:00Z')
        )
        conn.commit()
        print(' inserted admin')
    else:
        print(' admin exists')
    cur.execute('SELECT id,name,phone,national_id,role,status FROM farmers WHERE phone=?', ('0705488764',))
    print(' ROWS', cur.fetchall())
    conn.close()
