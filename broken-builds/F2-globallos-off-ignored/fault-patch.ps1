    @{ name    = 'F2-globallos-off-ignored'
       cluster = 'F2 - globalLOS off-writes silently dropped'
       collector = 'intended: los grid. MEASURED: 1653 identical - the globalLOS flags START off, so the f=2 off-writes are init-redundant and dropping them changes nothing'
       file    = 'rts\Lua\LuaSyncedCtrl.cpp'
       find    = "	losHandler->SetGlobalLOS(allyTeam, luaL_checkboolean(L, 2));
	return 0;"
       repl    = "	if (luaL_checkboolean(L, 2)) losHandler->SetGlobalLOS(allyTeam, true);
	return 0;"
       # Retained as the measurement that only the stuck-ON direction is
       # expressible for this content. Expected exit 0 in sweeps.
       # VERIFIED 2 Sep 2026 by citation (handoff item 9): CLosHandler::Init does
       # globalLOS.fill(false) (LosHandler.cpp:711), so the flags do start off and the
       # f=2 off-writes are init-redundant as claimed above.
       # LIVENESS 2 Sep 2026 (handoff item 9, static): the f=2 globallos phase
       # (chk3_oracle.lua:420-425) calls Spring.SetGlobalLos(0, false) and (1, false), so the
       # patched line runs twice with false and skips the write both times; the third call
       # (2, true) takes the kept branch. Live fault, init-redundant by LosHandler.cpp:711.
       expectedExit = 0   # behaviour-preserving change: the wrapper must PASS (sweep sentinel)
       sigName = 'no surface moves; init-redundant writes' },
