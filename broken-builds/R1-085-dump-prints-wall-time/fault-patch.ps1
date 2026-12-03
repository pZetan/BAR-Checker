    @{ name    = 'R1-085-dump-prints-wall-time'
       cluster = 'R1-085 Whole-dump agreement - the unprojected-field half: past f=600 the state dump prints the wall-clock game time in each unit''s speed line, a field the named-field projection does not carry, so the whole dumps of the runs differ while every projected field is identical'
       collector = 'the between-runs arm on ''#B RUNSDUMP <frames>'' (the SHA-256 of every non-dropped line of each dump, compared between h1, h4, h32 and gui of the same binary, never against the baseline)'
       file    = 'rts\System\Sync\DumpState.cpp'
       # DumpState writes one 'speed:' line per unit (DumpState.cpp:446), a field the projection does not
       # keep. Past f=600 the build prints gu->gameTime (GlobalUnsynced.h:82, the wall-clock game time,
       # accumulated from frame deltas in Game.cpp:1227) in front of the speed values - a value that differs
       # between the runs of one binary, the class the idea's unknown names. gs and gu resolve in this TU.
       # A first variant printed the unit's address instead and proved nothing: the addresses were
       # identical in every headless process (see R1-085-dump-prints-unit-address/FAILED-ATTEMPT.md).
       # Checker addition (chk3-run.ps1): the RUNSDUMP block per dump, measured byte-identical across the
       # four legs of the control run before being compared.
       find    = '		file << "\t\tunitID: " << u->id << " (name: " << u->unitDef->name << ")' + [char]10 + '";' + [char]10 + '		file << "\t\t\tpos: " << TapFloats(pos);' + [char]10 + '		file << "\t\t\tspeed: " << TapFloats(speed);'
       repl    = '		file << "\t\tunitID: " << u->id << " (name: " << u->unitDef->name << ")' + [char]10 + '";' + [char]10 + '		file << "\t\t\tpos: " << TapFloats(pos);' + [char]10 + '		file << "\t\t\tspeed: " << ((gs->frameNum > 600) ? gu->gameTime : 0.0f) << TapFloats(speed);'
       # MEASURED 6 Sep 2026, -Mode check -HeadlessExe spring-broken-headless.exe (headless target; stock gui,
       # as the sweep runs it), runs-v3/20260906-061115-check vs control runs-v3/20260906-055535-check: every
       # leg PASSes its baseline comparison (h1 1658, h4/h32/gui 1656 blocks identical - the projection does
       # not carry the speed line); the speed line reads e.g. 'speed: 29.5533...' on h1 and 'speed:
       # 17.1815...' on h4 (gu->gameTime differs per run); '#B RUNSDUMP 855-858' digests h1
       # 40dde575b0a6591af25c7aeb8e..., h4 5757c1057f6037f2f5ca47f878..., h32 29dfea6615563b2fad7061ed12...,
       # gui (stock) 5b466713c1a7a616e61380898b...; '#B RUNSDUMP 1320-1323' likewise all different; wrapper
       # 'LEGS h1/h4: first differing block runsonly|#B RUNSDUMP 1320-1323 (after 1371 identical)', the same
       # for h1/h32 and h1/gui, 'leg-agreement blocks compared: h1/gui=1371-then-differs
       # h1/h32=1371-then-differs h1/h4=1371-then-differs', 'OVERALL: FAIL', exit 1. (Identical outcome in
       # the first measurement, runs-v3/20260906-050847-check vs control 045534-check.)
       needsFullMatrix = $true   # detects on another leg than h1 or between legs; the sweep runs -Mode check for it
       # No expectedKinds: a FAIL-EXIT verdict carries no 'kinds:' part (as PROCDEATH-nonzero-exit).
       sigName = 'a per-run wall-clock value in an unprojected dump field past f=600: the runs'' RUNSDUMP digests differ while every projected field and every record matches' },
