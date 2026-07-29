import sqlite3
from pathlib import Path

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
    print(' COLS', [r[1] for r in cur.execute('PRAGMA table_info(farmers);')])
    try:
        cur.execute('SELECT id,name,phone,national_id,role,password_hash,status FROM farmers WHERE phone=?', ('0705488764',))
        rows = cur.fetchall()
        print(' ROWS', rows)
    except Exception as e:
        print(' ERR', type(e).__name__, e)
    conn.close()
