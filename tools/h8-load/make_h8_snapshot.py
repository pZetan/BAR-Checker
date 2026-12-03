# make_h8_snapshot.py - h8's bench snapshot with a fixed number of copied units (15 Oct 2026, the operator: h8's load raised
# by copying existing units on their own teams, near the unit they copy, so a faster current engine runs h8's
# window at ~20 ms a frame again; the count is fixed per baseline and raised again when the engines get faster).
#
# Reads the original snapshot (benchmark_snapshot.original.lua beside this script, the original capture) and writes the
# snapshot h8 stages (runtime-install\rt\benchmark_snapshot.lua). The copies are extra entries of S.units, so the bench
# gadget spawns them at frame 300 with the snapshot's own units (benchmark_playback.lua spawnUnit); nothing else changes.
#   - which units: spread evenly over the snapshot's units in file order, so each team gains about the same share; the
#     commanders are never copied (the gadget's own commander rule, benchmark_playback.lua isCommander: names starting
#     armcom / corcom / legcom - the game's end-of-game logic counts commanders)
#   - each copy: the copied record unchanged except a new origID above every origID in the file (the replay's births,
#     deaths and orders name origIDs, so a copy gets none of them and never takes an original's mapping - unitMap), its
#     position moved by --offset elmos in x and z (clamped to the box of the snapshot's unit positions), and its build
#     orders (negative command ids) dropped, so a copy builds nothing the replay did not record
#   - placement in the file: new 'local T = S.units' chunks of at most 300 records (the file's own chunk size) after the
#     last units chunk
import argparse, hashlib, re, sys, collections

ap = argparse.ArgumentParser()
ap.add_argument('--orig', required=True)
ap.add_argument('--out', required=True)
ap.add_argument('--copies', type=int, required=True)
ap.add_argument('--offset', type=float, default=48.0)
a = ap.parse_args()

raw = open(a.orig, 'rb').read()
src = raw.decode('utf-8')
if '\r' in src:
    sys.exit('ERROR: the original has CR line ends; this script expects LF only')
lines = src.split('\n')

UNIT = re.compile(r'^T\[#T\+1\]=\{origID=(\d+),defID=\d+,defName="([^"]*)",team=(\d+),pos=\{([-0-9.]+),([-0-9.]+),([-0-9.]+)\}')
section = None
units = []
last_units_end = None
for i, l in enumerate(lines):
    if l.startswith(';(function() local T = S.units'):
        section = 'u'; continue
    if l.startswith(';(function() local T = S.features'):
        section = 'f'; continue
    if l.startswith(';(function() E['):
        section = 'e'
    if section == 'u':
        if l == 'end)()':
            last_units_end = i
        else:
            m = UNIT.match(l)
            if m:
                units.append((l, m))
if last_units_end is None or not units:
    sys.exit('ERROR: no units chunk found')

max_id = max(int(x) for x in re.findall(r'origID=(\d+)', src))
xs = [float(m.group(4)) for _, m in units]; zs = [float(m.group(6)) for _, m in units]
x0, x1, z0, z1 = min(xs), max(xs), min(zs), max(zs)

eligible = [(l, m) for l, m in units if m.group(2)[:6] not in ('armcom', 'corcom', 'legcom')]
n = a.copies
if n < 0 or not eligible:
    sys.exit('ERROR: --copies must be 0 or more (and the snapshot must hold units to copy)')
# 9 Nov 2026 (the operator): more copies than eligible units - each further round copies the units again, its offset
# turned a quarter round each time (+x+z, -x-z, +x-z, -x+z) and widened every four rounds, so no two copies of a unit
# share a place; a count up to the eligible units is one round and writes exactly what this script wrote before
E = len(eligible)
OFFS = [(1, 1), (-1, -1), (1, -1), (-1, 1)]
rounds = []
left, j = n, 0
while left > 0:
    take = min(left, E)
    r = take / E
    picked = [eligible[k] for k in range(E) if int((k + 1) * r) > int(k * r)]
    assert len(picked) == take, (len(picked), take)
    sx, sz = OFFS[j % 4]
    w = a.offset * (1 + j // 4)
    rounds.append((picked, sx * w, sz * w))
    left -= take
    j += 1

BUILD = re.compile(r'\{id=-\d+,opts=\d+,params=\{[^}]*\}\},')
POS = re.compile(r'pos=\{([-0-9.]+),([-0-9.]+),([-0-9.]+)\}')
new = []
per_team = collections.Counter()
dropped_builds = 0
k = 0
for picked, dx, dz in rounds:
    for l, m in picked:
        nid = max_id + 1 + k
        k += 1
        rec = l.replace('T[#T+1]={origID=%s,' % m.group(1), 'T[#T+1]={origID=%d,' % nid, 1)
        px = min(max(float(m.group(4)) + dx, x0), x1)
        pz = min(max(float(m.group(6)) + dz, z0), z1)
        rec = POS.sub('pos={%.9f,%s,%.9f}' % (px, m.group(5), pz), rec, count=1)
        rec, nb = BUILD.subn('', rec)
        dropped_builds += nb
        new.append(rec)
        per_team[int(m.group(3))] += 1

chunks = []
for c in range(0, len(new), 300):
    chunks.append(';(function() local T = S.units')
    chunks.extend(new[c:c + 300])
    chunks.append('end)()')
out_lines = lines[:last_units_end + 1] + chunks + lines[last_units_end + 1:]
data = '\n'.join(out_lines).encode('utf-8')
with open(a.out, 'wb') as fh:
    fh.write(data)
back = open(a.out, 'rb').read()
if back != data:
    sys.exit('ERROR: the written file does not read back identical')
total, sec = 0, None   # unit records inside the units chunks only (the features chunks use the same record form)
for l in back.decode('utf-8').split('\n'):
    if l.startswith(';(function() local T = S.units'): sec = 'u'; continue
    if l.startswith(';(function() local T = S.features') or l.startswith(';(function() E['): sec = 'x'
    if sec == 'u' and UNIT.match(l): total += 1
teams = collections.Counter(int(m.group(3)) for _, m in units)
print('snapshot units %d (teams %s), copies %d (teams %s), total %d; origIDs %d-%d; offset %.0f; build orders dropped %d; sha256 %s'
      % (len(units), dict(sorted(teams.items())), n, dict(sorted(per_team.items())), total,
         max_id + 1, max_id + n, a.offset, dropped_builds, hashlib.sha256(back).hexdigest()[:16]))
if total != len(units) + n:
    sys.exit('ERROR: unit records in the output %d, expected %d' % (total, len(units) + n))

# 9 Nov 2026: each team's most units at once until h8's quit - its snapshot units and copies from the spawn at 300, then
# the replay's births and deaths to frame 3000 (chk3-run.ps1's ChkQuitFrame) - to size the start script's team limits
# (chk_pace_team0_limit) against: a team at its limit has births and copies refused (benchmark_playback.lua CreateUnit)
cap = int(re.search(r'^S\.frame = (\d+)', src, re.M).group(1))
last_event = cap + (3000 - 300)
team_of = {int(m.group(1)): int(m.group(3)) for _, m in units}
cur = collections.Counter(int(m.group(3)) for _, m in units) + per_team
peak = collections.Counter(cur)
EV = re.compile(r'E\[(\d+)\]=\{(.*)\} end\)\(\)$')
BIRTH = re.compile(r'\{origID=(\d+),defID=\d+,defName="[^"]*",team=(\d+)')
for l in lines:
    if not l.startswith(';(function() E['):
        continue
    me = EV.search(l)
    if not me or int(me.group(1)) > last_event:
        continue
    body = me.group(2)
    if 'births=' in body:
        for b in BIRTH.finditer(body.split('births=', 1)[1].split('deaths=')[0].split('orders=')[0]):
            team_of[int(b.group(1))] = int(b.group(2)); cur[int(b.group(2))] += 1
    if 'deaths=' in body:
        for d in re.finditer(r'\{origID=(\d+)\}', body.split('deaths=', 1)[1].split('orders=')[0]):
            t = team_of.get(int(d.group(1)))
            if t is not None: cur[t] -= 1
    for t in cur: peak[t] = max(peak[t], cur[t])
print('copy rounds %d; most units at once to frame 3000 by team %s' % (len(rounds), dict(sorted(peak.items()))))
