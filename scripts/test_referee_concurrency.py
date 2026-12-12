#!/usr/bin/env python3
"""Real concurrent DB connections. Refuses anything except explicitly isolated CI.
Not a Google/Auth/PostgREST integration test and never a live-project load test.
"""
import concurrent.futures
import json
import os
import threading
import uuid
from datetime import datetime, timedelta, timezone
import psycopg

assert os.environ.get('TERRASTEP_ISOLATED_TEST_DB') == '1', 'Isolated DB opt-in required'
assert os.environ.get('PGHOST') in ('localhost', '127.0.0.1'), 'Never run this fixture seed against live Supabase'
users = [str(uuid.uuid4()), str(uuid.uuid4())]
walks = [str(uuid.uuid4()), str(uuid.uuid4())]
cell = '89acacacacacaca'
start = datetime.now(timezone.utc).replace(microsecond=0) - timedelta(minutes=10)
points = [dict(lat=34.16, lon=73.22+i*.00008, timestampUtcMs=int((start+timedelta(seconds=10*i)).timestamp()*1000),
               elapsedRealtimeMs=100000+i*10000, accuracy=5, steps=i*12, segmentIndex=0, mock=False) for i in range(19)]
barrier = threading.Barrier(2)

def submit(i):
    barrier.wait(timeout=20)
    # The fail-fast shared lock may reject one contender; a genuine retry must
    # succeed idempotently after the winner releases its transaction.
    for attempt in range(10):
        try:
            with psycopg.connect() as conn:
                conn.execute("select set_config('request.jwt.claim.sub', %s, true)", (users[i],))
                result = conn.execute('select public.verify_walk(%s,%s::jsonb)', (walks[i],json.dumps(points))).fetchone()[0]
                return result
        except psycopg.errors.LockNotAvailable:
            # Wait for the lock with a bounded timeout outside the award call.
            with psycopg.connect() as wait:
                wait.execute("set local lock_timeout='10s'")
                wait.execute('select pg_advisory_xact_lock(8472026)')
    raise AssertionError('Referee stayed busy beyond bounded retries')

try:
    with psycopg.connect() as conn:
        for user, walk in zip(users, walks):
            conn.execute('insert into auth.users(id,email) values(%s,%s)', (user,user+'@example.invalid'))
            conn.execute('update public.profiles set adult_confirmed=true,competition_opt_in=true where id=%s', (user,))
            conn.execute('insert into public.walk_tickets(user_id,client_id,issued_at) values(%s,%s,%s)',(user,walk,start))
            conn.execute("insert into public.activities(user_id,client_id,title,started_at,ended_at,active_seconds,distance_m,measured_steps) values(%s,%s,'CONCURRENCY TEST',%s,%s,180,150,216)",(user,walk,start,start+timedelta(minutes=3)))
        conn.execute("insert into public.pilot_cells(cell_id,boundary,enabled,reviewed_at) values(%s,extensions.st_geomfromtext('POLYGON((73.21 34.15,73.24 34.15,73.24 34.18,73.21 34.18,73.21 34.15))',4326),true,now())",(cell,))
    with concurrent.futures.ThreadPoolExecutor(max_workers=2) as pool:
        results = list(pool.map(submit, range(2)))
    assert all(r['status'] == 'verified' for r in results), results
    with psycopg.connect() as conn:
        owners = conn.execute('select owner_id from public.cell_owners where cell_id=%s',(cell,)).fetchall()
        assert len(owners) == 1 and str(owners[0][0]) in users, owners
        count = conn.execute('select count(*) from public.contributions where cell_id=%s',(cell,)).fetchone()[0]
        for i in range(2):
            conn.execute("select set_config('request.jwt.claim.sub', %s, true)",(users[i],))
            replay = conn.execute('select public.verify_walk(%s,%s::jsonb)',(walks[i],json.dumps(points))).fetchone()[0]
            assert replay == results[i]
            total = conn.execute('select sum(minutes) from public.contributions where user_id=%s',(users[i],)).fetchone()[0]
            assert 2.999 <= float(total) <= 3, total
        assert conn.execute('select count(*) from public.contributions where cell_id=%s',(cell,)).fetchone()[0] == count
    print('PASS: concurrent challengers, bounded busy retry, one owner, no replay awards')
finally:
    with psycopg.connect() as conn:
        conn.execute('delete from auth.users where id=any(%s::uuid[])',(users,))
        for table in ['territory_styles','ownership_versions','cell_owners','contributions']:
            conn.execute(f'delete from public.{table} where cell_id=%s',(cell,))
        conn.execute('delete from public.pilot_cells where cell_id=%s',(cell,))
