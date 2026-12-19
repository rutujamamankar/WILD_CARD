import sqlite3
import os

db_path = 'assets/db/wildcard.db'
if not os.path.exists(db_path):
    print('DB not found at', db_path)
    exit(1)

conn = sqlite3.connect(db_path)
conn.row_factory = sqlite3.Row
cursor = conn.cursor()

cursor.execute("SELECT name FROM sqlite_master WHERE type='table';")
tables = [r[0] for r in cursor.fetchall()]
print('Tables:', tables)

for t in tables:
    cursor.execute(f"PRAGMA table_info({t});")
    cols = [r[1] for r in cursor.fetchall()]
    print(f"{t}: {cols}")

print("\n--- exemplar_gallery sample ---")
if 'exemplar_gallery' in tables:
    cursor.execute("SELECT * FROM exemplar_gallery LIMIT 10;")
    for r in cursor.fetchall():
        print(dict(r))

print("\n--- biometric_profiles sample ---")
if 'biometric_profiles' in tables:
    cursor.execute("SELECT * FROM biometric_profiles LIMIT 5;")
    for r in cursor.fetchall():
        d = dict(r)
        if 'embedding' in d:
            d['embedding'] = f"<blob {len(d['embedding'])} bytes>" if d['embedding'] else None
        print(d)

print("\n--- tigers sample ---")
cursor.execute("SELECT * FROM tigers LIMIT 5;")
for r in cursor.fetchall():
    print(dict(r))
