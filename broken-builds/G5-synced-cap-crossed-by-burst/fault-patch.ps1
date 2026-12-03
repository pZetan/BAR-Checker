    @{ name    = 'G5-synced-cap-crossed-by-burst'
       cluster = 'G5 - synced-Lua memory streaming toward the allocator cap; a mis-set per-handle cap is crossed by the burst'
       collector = "wrapper short-output rule: MISSING blocks after '#B S 360' ('short output = FAIL'), because the engine treats any Lua OOM as fatal (LuaUser.cpp:272 refusal -> Fatal OOM log -> SpringApp::Kill fromRun=1 in the same frame)"
       file    = 'rts\lib\lua\include\LuaUser.cpp'
       find    = "	if ((nsize > osize) && (gLuaAllocState.allocedBytes.load() > SLuaAllocLimit::MAX_ALLOC_BYTES)) {"
       repl    = "	if ((nsize > osize) && ((gLuaAllocState.allocedBytes.load() > SLuaAllocLimit::MAX_ALLOC_BYTES) || (lcd->synced && (las->numLuaAllocs.load() > 1185000) && (las->allocedBytes.load() > (66u << 20))))) {"
       # A 66 MiB cap on the synced handle, armed only past its 1,185,000th allocation
       # (the frame-guard substitute: gs is not reachable in this library file; the
       # burst begins at ~1,185,600). Measured base (diagnostic run
       # runs-v3/20260902-163529-quick): synced usage 63,980 KB at f=404 and 71,920 KB
       # at f=406, so the f=405 'lua-alloc-burst' 60000-table step is what crosses
       # 66 MiB (67,584 KB) - about 3.5 MiB into the burst. Sibling build
       # G5-synced-alloc-refused-in-burst trips on a count instead of a level.
       # MEASURED 2 Sep 2026: exit 1 in 23.7s, two '[f=0000405] Fatal: OOM synced=1
       # {alloced,maximum}={163171980,1610612736}' lines then SpringApp::Kill; results
       # end at '#B AI 360' + '#B SHUTDOWN 0' (35 blocks vs 843, ph lines 24 vs 141,
       # last 'ph 360 terraform ok', dumps=0); wrapper 'FAIL - MISSING block
       # chk_results_ui|#B EV 420 (short output = FAIL) [6 differ, 1576 missing]'.
       # (control runs-v3/20260902-144438-check vs broken runs-v3/20260902-164543-quick)
       expectedKinds = @('f', 'pc', 'u', 'wpn', 'grp', 'cmd', 'mt', 't', 'p', 'ally', 'los', 'ulife', 'tbo', 'rp', 'w', 'cfg', 'hm', 'q', 'sel', 'ph', 'syncb', 'ai', 'umf', 'end', 'ids', 'FeatureCreated', 'PlayerChanged', 'FeatureDestroyed', 'UnitCmdDone', 'TeamDied', 'UnitDestroyed', 'UnitIdle', 'UnitCreated', 'UnitFinished', 'UnitEnteredWater', 'UnitEnteredLos', 'UnitEnteredRadar', 'gs', 'selcount', 'selsorted', 'UnitLeftLos', 'UnitLeftRadar', 'GroupChanged', 'UnitCommand/64', 'UnitDamaged/64', 'RecvLuaMsg', 'UnitEnteredAir', 'UnitSeismicPing', 'UnitLeftAir', 'UnitLeftWater', 'GamePaused', 'StockpileChanged', 'UnitFromFactory', 'UnitStunned', 'Console', 'GameOver', 'WidgetInit', 'XCall', 'uishutdown', 'AI_STATE_CHANGED', 'GAME_FRAME_PROGRESS', 'KEYFRAME', 'SYNCRESPONSE', 'TEAM', 'CHAT', 'GAMEOVER', 'PAUSE', 'PLAYERSTAT')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'process exits at f=405 when the burst crosses the cap; 1576 blocks missing' },
