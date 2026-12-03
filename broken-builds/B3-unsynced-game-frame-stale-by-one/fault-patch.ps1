# B3 / K17 (24 Sep 2026): a stale presentation clock. Past frame 300 an UNSYNCED Lua state's Spring.GetGameFrame
# answers one less than the frame whose callins were delivered (synced states unchanged). The widget's offsets read
# outside callins (frame read minus last delivered GameFrame argument) become -1. Gated at 300 for gui2 (ends at 360).
@{
name = 'B3-unsynced-game-frame-stale-by-one'
file = 'rts\Lua\LuaSyncedRead.cpp'
target = 'spring'
expectedExit = 1
expectedKinds = @('k17')   # record kinds this build must move, copied from the FAIL line's kinds: part
# MEASURED 24 Sep 2026: -Mode check -GuiExe spring-broken.exe, runs-v3/20260924-2302xx-check against the b7fix pin: "gui2: FAIL - block 'chk_results_ui|#B EV 360' differs [2 differ, 0 missing, 0 extra of 63] kinds: chk_results_ui[gs=2 k17=2]", OVERALL FAIL 112.1 s: the k17 sets read -1, the gs line's frame too
cluster = 'B3 / K17: Spring.GetGameFrame answers an unsynced state one frame behind the delivered state, past frame 300'
collector = 'gui2''s ''k17 offsets Update=<set> DrawWorld=<set> DrawScreen=<set>'' line at each gui2 checkpoint (base {0} each)'
find = @('	const int simFrames = gs->GetLuaSimFrame();
	const int dayFrames = GAME_SPEED * (24 * 60 * 60);
')
repl = @('	// ONE FAULT (B3 / K17, 24 Sep 2026): unsynced states read a clock one frame behind, past frame 300
	const int simFrames = gs->GetLuaSimFrame() - ((!CLuaHandle::GetHandleSynced(L) && gs->frameNum > 300) ? 1 : 0);
	const int dayFrames = GAME_SPEED * (24 * 60 * 60);
')
}
