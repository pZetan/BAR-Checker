# measure.py <ctl-run-dir> <run-dir> [EventName ...]
# Universal external signature measurement for a broken-build run vs control:
#  - per-block-type differing block counts (S/U/SD/UD/AI/PERLEG/SYNCB/EV/EVNET/L/LD/...)
#  - synced-stream identity after the frozen R4 drops
#  - per-event raw line counts for any requested event names
import io, sys, os, hashlib
ctl, run = sys.argv[1], sys.argv[2]
events = sys.argv[3:]
R4 = ('grp GameID=', 'grp ainame_', ' syncVer: ', '  gameID: ')
def blocks(path):
    out = {}; key=None; buf=[]; seen={}
    if not os.path.exists(path): return out
    for l in io.open(path, encoding='utf-8', errors='replace'):
        l = l.rstrip('\n')
        if l.startswith('#B '):
            if key is not None:
                out[key] = hashlib.sha256('\n'.join(buf).encode()).hexdigest()
            k = l
            seen[k] = seen.get(k, 0) + 1
            key = k if seen[k] == 1 else f'{k} ##{seen[k]}'
            buf = []
        elif key is not None:
            if not l.startswith(R4): buf.append(l)
    if key is not None:
        out[key] = hashlib.sha256('\n'.join(buf).encode()).hexdigest()
    return out
def btype(k): return k.split()[1]
for fn in ('h1-chk_results.txt', 'h1-chk_results_ui.txt'):
    a, b = blocks(os.path.join(ctl, fn)), blocks(os.path.join(run, fn))
    per = {}
    for k in set(a) | set(b):
        if a.get(k) != b.get(k):
            per[btype(k)] = per.get(btype(k), 0) + 1
    tag = 'SYNCED-FILE' if fn == 'h1-chk_results.txt' else 'UI-FILE'
    if per:
        print(f'{tag} differing blocks: ' + ' '.join(f'{t}={n}' for t, n in sorted(per.items())))
    else:
        print(f'{tag}: all blocks identical')
for ev in events:
    def cnt(d):
        p = os.path.join(d, 'h1-chk_results_ui.txt')
        return sum(1 for l in io.open(p, encoding='utf-8', errors='replace') if l.startswith(ev + ' '))
    print(f'EVENT {ev}: ctl={cnt(ctl)} run={cnt(run)}')
