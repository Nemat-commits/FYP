#!/usr/bin/env python3
"""Execute the actual Room migration SQL with SQLite and preserved v1 fixtures.
Does not substitute for an Android Room migration instrumentation test.
"""
import re
import sqlite3
from pathlib import Path

source = Path('android/app/src/main/kotlin/com/terrastep/fyp/db/TerrastepDatabase.kt').read_text()
assert 'fallbackToDestructiveMigration' not in source
statements = re.findall(r'db.execSQL\("([^"]+)"\)', source)
assert len(statements) == 8
with sqlite3.connect(':memory:') as db:
    db.execute('create table track_points (pointId integer primary key, sessionId text, hexCellId text)')
    db.execute('create table walk_sessions (sessionId text primary key, visitedHexIdsJson text)')
    db.execute("insert into track_points values (1,'original','legacy-cell')")
    db.execute("insert into walk_sessions values ('original','[]')")
    for sql in statements:
        db.execute(sql)
    assert db.execute('select sessionId,hexCellId,isMock from track_points').fetchone() == ('original','legacy-cell',1)
    assert db.execute('select sessionId,visitedHexIdsJson,ownerId from walk_sessions').fetchone() == ('original','[]',None)
    assert db.execute('select hasAltitude,hasSpeed from track_points').fetchone() == (0,0)
    assert db.execute('select observedMovingMs,estimatedActiveKcal,calorieModel,weightKg from walk_sessions').fetchone() == (0,None,None,None)
print('SQLite migration checks passed: original sessions/points preserved, legacy evidence untrusted, ownership not reassigned.')
