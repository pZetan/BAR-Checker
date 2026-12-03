    @{ name    = 'G5-synced-alloc-refused-in-burst'
       cluster = 'G5 - synced-Lua memory streaming toward the allocator cap; one synced allocation is refused mid-burst'
       collector = "wrapper short-output rule: MISSING blocks after '#B S 360' (chk3-run.ps1 verdict 'short output = FAIL'), because the engine treats any Lua OOM as fatal (LuaUser.cpp:272 refusal -> Fatal OOM log -> SpringApp::Kill fromRun=1 in the same frame)"
       file    = 'rts\lib\lua\include\LuaUser.cpp'
       find    = "	if ((nsize > osize) && (gLuaAllocState.allocedBytes.load() > SLuaAllocLimit::MAX_ALLOC_BYTES)) {"
       repl    = "	if ((nsize > osize) && ((gLuaAllocState.allocedBytes.load() > SLuaAllocLimit::MAX_ALLOC_BYTES) || (lcd->synced && (las->numLuaAllocs.load() == 1200000) && (++las->numLuaAllocs, true)))) {"
       # Guard: gs is not reachable in this library file, so the synced handle's own
       # allocation count is the clock. Measured in the diagnostic run
       # runs-v3/20260902-163529-quick (Spring.GetLuaMemUsage echoed from LuaUI under
       # -AllowPinMutation, oracle restored and re-hashed to the pin): the synced
       # count is 1,185,543 at f=404 and 1,308,297 at f=406, the burst adds ~7,940 KB
       # on a 63,980 KB base, so allocation 1,200,000 is ~14,500 allocations into
       # the f=405 'lua-alloc-burst' loop. Designed as refuse-once (the counter is
       # bumped as it fires); MEASURED that once is enough: the engine kills the
       # process on the first refusal.
       # MEASURED 2 Sep 2026: exit 1 in 23.7s, '[f=0000405] Fatal: OOM synced=1
       # {alloced,maximum}={161314832,1610612736}' then SpringApp::Kill; results end
       # at '#B AI 360' + '#B SHUTDOWN 0' (35 blocks vs 843, ph lines 24 vs 141,
       # dumps=0); wrapper 'FAIL - MISSING block chk_results_ui|#B EV 420 (short
       # output = FAIL) [6 differ, 1576 missing, 0 extra of 1653]'.
       # (control runs-v3/20260902-144438-check vs broken runs-v3/20260902-164022-quick)
       expectedKinds = @('f', 'pc', 'u', 'wpn', 'grp', 'cmd', 'mt', 't', 'p', 'ally', 'los', 'ulife', 'tbo', 'rp', 'w', 'cfg', 'hm', 'q', 'sel', 'ph', 'syncb', 'ai', 'umf', 'end', 'ids', 'FeatureCreated', 'PlayerChanged', 'FeatureDestroyed', 'UnitCmdDone', 'TeamDied', 'UnitDestroyed', 'UnitIdle', 'UnitCreated', 'UnitFinished', 'UnitEnteredWater', 'UnitEnteredLos', 'UnitEnteredRadar', 'gs', 'selcount', 'selsorted', 'UnitLeftLos', 'UnitLeftRadar', 'GroupChanged', 'UnitCommand/64', 'UnitDamaged/64', 'RecvLuaMsg', 'UnitEnteredAir', 'UnitSeismicPing', 'UnitLeftAir', 'UnitLeftWater', 'GamePaused', 'StockpileChanged', 'UnitFromFactory', 'UnitStunned', 'Console', 'GameOver', 'WidgetInit', 'XCall', 'uishutdown', 'AI_STATE_CHANGED', 'GAME_FRAME_PROGRESS', 'KEYFRAME', 'SYNCRESPONSE', 'TEAM', 'CHAT', 'GAMEOVER', 'PAUSE', 'PLAYERSTAT')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'process exits at f=405; 1576 of 1653 blocks missing' },
