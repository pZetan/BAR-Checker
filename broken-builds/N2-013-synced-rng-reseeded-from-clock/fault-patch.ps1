    @{ name    = 'N2-013-synced-rng-reseeded-from-clock'
       cluster = 'N2-013 Repeat-run determinism - synced state made wall-clock dependent (the synced RNG reseeded from the clock at f=601)'
       collector = 'the S/U synced records (every random-dependent ''u'', ''p'', ''f'' line) compared by the wrapper against the embedded baseline, and the leg-agreement comparison between legs of the same build'
       file    = 'rts\Game\Game.cpp'
       # CGame::SimFrame; at f=601 the synced RNG is reseeded from spring_gettime(), so every later
       # random outcome depends on the wall clock: the run cannot reproduce the baseline or itself.
       # gsRNG and spring_gettime resolve in this TU.
       find    = '	good_fpu_control_registers("CGame::SimFrame");'
       repl    = '	good_fpu_control_registers("CGame::SimFrame"); if (gs->frameNum == 601) gsRNG.SetSeed((uint32_t)spring_gettime().toMilliSecsi(), false);'
       # MEASURED 5 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260905-133253-quick
       # vs control runs-v3/20260905-104634-check: S 600 identical; '#B S 660' 92 ctl-only / 92 run-only
       # u lines (e.g. unit 176 health 301.473999023 -> 308.231506348, unit 207 position and heading
       # move); 1039 of 1654 blocks differ, the dump block for frame 1320 MISSING (seed-keyed);
       # wrapper "QUICK (incomplete): FAIL - MISSING block 'dump1320-1323|frame: 1320, seed: 20260825'
       # (short output = FAIL)", exit 1.
       expectedKinds = @('u', 'pc', 'wpn')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'synced RNG reseeded from the clock at f=601: every random-dependent record moves from S 660, no two runs agree' },
