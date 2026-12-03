# R1-085-dump-prints-unit-address - failed attempt (6 Sep 2026)

Patch (rts/System/Sync/DumpState.cpp, the unit block): the 'speed:' line, a field the named
projection does not keep, is prefixed with the unit's memory address past f=600
(`((gs->frameNum > 600) ? (const void*)u : (const void*)nullptr)`). Built for the headless target.

Measured: -Mode check -HeadlessExe spring-broken-headless.exe (stock gui), runs-v3/20260906-050353-check
vs control runs-v3/20260906-045534-check: every leg PASSes its baseline comparison (the projection
does not carry the speed line); the between-runs '#B RUNSDUMP' digests of h1, h4 and h32 are
IDENTICAL to each other (855-858: ada11154f94031e3ab3e6b96..., 1320-1323: bec8963855c86f320b98d248...)
and only the stock gui differs; 'LEGS h1/gui: first differing block runsonly|#B RUNSDUMP 1320-1323',
'leg-agreement blocks compared: h1/gui=1371-then-differs h1/h32=1373 h1/h4=1373', exit 1.

Why it proves nothing: the printed addresses are the same in every headless process
('speed: 00007FF715FF5AF0...' in both h1-dump855-858.txt and h4-dump855-858.txt) - the unit
objects map at the same virtual address in each process of the same executable on this machine -
so the three runs of the broken binary agree, and the only disagreement is between the broken
headless binary and the stock gui binary, which the rules call trivial. An address is not a
per-process value here.

Replaced by R1-085-dump-prints-wall-time (the same line prefixed with gu->gameTime, the wall-clock
game time, which differs between the runs of one binary). No executable is kept here.
