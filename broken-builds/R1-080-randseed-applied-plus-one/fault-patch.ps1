    @{ name    = 'R1-080-randseed-applied-plus-one'
       cluster = 'R1-080 Initial synced random seed - the client applies a different seed than the server sent'
       collector = 'the dump preamble''s initSeed field (chk3-run.ps1:339, DumpState prints gsRNG.GetInitSeed()) and every random-dependent synced record (S/U ''u'' lines from frame 60), compared by the wrapper against the embedded baseline'
       file    = 'rts\Net\NetCommands.cpp'
       # NETMSG_RANDSEED (NetCommands.cpp:534-538) seeds the synced RNG with the value the server
       # sent; the fault applies seed + 1. Load-time, so guard-free. The NET view still carries the
       # server's RANDSEED (8) payload unchanged - it is the client's application that differs.
       find    = '				gsRNG.SetSeed(*((uint32_t*)&inbuf[1]), true);'
       repl    = '				gsRNG.SetSeed(*((uint32_t*)&inbuf[1]) + 1u, true);'
       # MEASURED 5 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260905-133019-quick
       # vs control runs-v3/20260905-104634-check: '#B S 60' already differs (430 ctl-only / 428 run-only
       # u lines, the randomly scattered spawns land elsewhere, e.g. unit 55 8368.544/1531.086 ->
       # 7162.463/1653.008); the two dump blocks are MISSING because their keys carry the seed
       # ('frame: 855, seed: 20260825' vs the run's seed 20260826) - 10 missing, 10 extra; 1264 of 1654
       # blocks differ. Wrapper "QUICK (incomplete): FAIL - MISSING block 'dump1320-1323|frame: 1320,
       # seed: 20260825' (short output = FAIL)", exit 1.
       expectedKinds = @('u', 'pc', 'cmd')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'the applied seed is off by one: every random outcome moves from S 60 and the seed-keyed dump blocks go missing' },
