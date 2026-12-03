    @{ name    = 'N3-001-startpos-x-parsed-shifted'
       cluster = 'N3-001 Start-script parsing - a team start position is parsed wrongly, so the initial world differs; the setup-delivery half is the sibling build N3-001-setup-delivery-drops-ai-section'
       collector = 'the frame-0 S/U ''u'' lines (the commanders BAR spawns at the team start positions) and the L ''ids'' sample, compared by the wrapper against the embedded baseline'
       file    = 'rts\Sim\Misc\TeamBase.cpp'
       # TeamBase::SetValue parses StartPosX/StartPosZ from the start script (TeamBase.cpp:92-99);
       # BAR's game_initial_spawn.lua places each commander at Spring.GetTeamStartPosition. The fault
       # shifts every parsed StartPosX by +128. Load-time, so guard-free.
       find    = '				startPos.x = atoi(value.c_str());'
       repl    = '				startPos.x = atoi(value.c_str()) + 128;'
       # MEASURED 5 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260905-131516-quick
       # vs control runs-v3/20260905-104634-check: '#B S 0' differs in 12 lines, the 12 commanders, e.g.
       # 'u 6800 52 0 0 1500.000000000 ...' -> 'u 6800 52 0 0 1628.000000000 ...' (x + 128, def and
       # health unchanged); '#B L 0' likewise; 1274 of 1654 blocks differ, 0 missing; kinds u=149656
       # cmd=26672. Wrapper "QUICK (incomplete): FAIL - block 'chk_results_ui|#B L 0' differs", exit 1.
       expectedKinds = @('u', 'pc', 'cmd')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'start positions parsed +128 in x: the 12 commanders stand 128 elmo east at frame 0' },
