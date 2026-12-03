# 24 Sep 2026, built for B27 (the SYNCED bridge published every frame) and MEASURED not to be its fitting fault: the
# bridge read (projectSyncedBridge, chk3_oracle.lua) runs inside the unsynced half's RecvFromSynced handler, which the
# synced half's SendToUnsynced calls synchronously from its own GameFrame, so a late unsynced GameFrame never moves
# 'syncb' (pub_f stayed = read on every SYNCB block). Kept as its own case: past f=600 the unsynced LuaRules half's
# GameFrame(f) is delivered one sim frame late (held here, delivered at the next SimFrame after synced frame f+1 ran;
# the argument stays f; a restarted frame counter drops the held frame). What the checker sees: the dumpstate command
# the unsynced half issues at 1320 lands a frame late (the '#B dump1320-1323|frame: 1320' block goes MISSING: K07's
# record), the group churn's selection commands land a frame late (the 'sel'/'selids'/'seldefs'/'seltally' lines of the
# PERLEG blocks and the widget's 'u'/'sel'/'selsorted'/'grp'/'selcount' lines move). The fitting B27 fault is
# B27-synced-to-unsynced-delivery-held-one-frame.
@{
name = 'B27-unsynced-luarules-gameframe-delivered-one-frame-late'
file = 'rts\Lua\LuaHandle.cpp'
target = 'both'
expectedExit = 1
expectedKinds = @('sel', 'selids', 'u', 'selsorted')   # record kinds this build must move, copied from the FAIL line's kinds: part
# MEASURED 24 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260924-213155-quick against the
# B23 pin: "QUICK (incomplete): FAIL - MISSING block 'dump1320-1323|frame: 1320, seed: 20260825' (short output = FAIL)
# [35 differ, 4 missing, 2 extra of 780; by stream: chk_results_ui=30 dump1320-1323=4 dump855-858=4 chk_results=3]
# kinds: chk_results[sel=6 seldefs=6 selids=6 seltally=6] chk_results_ui[u=600 sel=40 selsorted=36 grp=27 selcount=26
# GroupChanged=3 TeamDied=3] dump...", exit 1, 87 s; every 'syncb' line identical to the baseline.
cluster = 'unsynced gadget GameFrame delivered one sim frame late (its dumpstate and selection commands land a frame late)'
collector = 'the syncb lines of the #B SYNCB blocks past 600 (read and pub_f are two raw fields; the wrapper compares the block to the baseline); the unsynced per-leg checkpoint blocks read at the same delivery'
find = @('	RunDelayedFunctions(frameNum);

	LUA_CALL_IN_CHECK(L);')
repl = @('	// ONE FAULT (B27, 24 Sep 2026): past f=600 the unsynced LuaRules half''s GameFrame(f) is delivered one sim
	// frame late (held here, delivered at the next SimFrame after synced frame f+1 ran; the argument stays f).
	// A restarted frame counter (a new game) drops the held frame.
	if (!GetHandleSynced(L) && GetName() == "LuaRules" && gs->frameNum > 600) {
		static int chkHeld = -1;
		const int chkPrev = chkHeld;
		chkHeld = frameNum;
		if (chkPrev < 0 || chkPrev > frameNum) return;
		frameNum = chkPrev;
	}
	RunDelayedFunctions(frameNum);

	LUA_CALL_IN_CHECK(L);')
}
