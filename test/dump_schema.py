import sqlite3

conn = sqlite3.connect('assets/db/wildcard.db')
c = conn.cursor()
c.execute("SELECT name, sql FROM sqlite_master WHERE type='table'")
for name, sql in c.fetchall():
    print(f"=== {name} ===")
    print(sql)
    print()
