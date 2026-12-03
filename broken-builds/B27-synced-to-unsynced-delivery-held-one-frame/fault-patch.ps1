# B27 (24 Sep 2026): the SYNCED bridge value is published by the synced half on EVERY frame (chk3_oracle.lua, top of
# gadget:GameFrame) and read by the unsynced half at each checkpoint inside its RecvFromSynced handler ('chkD1' ->
# onD1 -> projectSyncedBridge: 'syncb read=<f> pub_f=<f> ...'). Before 24 Sep it was published only at the checkpoints,
# so a synced-to-unsynced delivery late by under 60 frames still read its own checkpoint's value. This build is that
# late delivery: past f=600 CSyncedLuaHandle::SendToUnsynced no longer calls the unsynced half's RecvFromSynced at once
# but hands the call, through the unsynced state's own Script.DelayByFrames(1, RecvFromSynced, ...), to the handle's
# delayed-call list for the next frame (CLuaHandle::RunDelayedFunctions at the top of its GameFrame, LuaHandle.cpp:825/
# 867), i.e. it runs after synced frame f+1 published f+1. Nothing else changes: the synced half, LuaUI, LuaGaia and
# the unsynced GameFrame itself are untouched; a state without Script.DelayByFrames or RecvFromSynced delivers as before.
@{
name = 'B27-synced-to-unsynced-delivery-held-one-frame'
file = 'rts\Lua\LuaHandleSynced.cpp'
target = 'headless'
expectedExit = 1
expectedKinds = @('syncb')   # record kinds this build must move, copied from the FAIL line's kinds: part
# MEASURED 24 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260924-2146xx-quick against the
# B24 pin (baseline runs-v3/20260924-213557-baseline, plain check 20260924-213835-check PASS, paused check PASS): every
# unsynced checkpoint projection past 600 ran one frame late, so its reads see frame f+1 - "QUICK (incomplete): FAIL -
# block 'chk_results|#B U 660' differs [123 differ, 0 missing, 0 extra of 780; by stream: chk_results=123] kinds:
# chk_results[pc=23736 u=9957 f=7091 p=2709 wpn=2600 t=166 w=144 cmd=116 syncb=38 q=36 selids=18 seldefs=10 seltally=10
# sel=6 end=4]", exit 1, 87.2 s. The bridge lines read 'syncb read=<f> pub_f=<f+1> ...' from SYNCB 660 on: the record
# B27 was made for (with the checkpoint-only publication of before 24 Sep they would have read pub_f=<f>). The
# GameFrame-late build (B27-unsynced-luarules-gameframe-delivered-one-frame-late) never moved syncb.
cluster = 'B27: synced-to-unsynced delivery (SendToUnsynced -> RecvFromSynced) held one frame; the bridge read sees the next frame''s publication'
collector = 'the syncb lines of the #B SYNCB blocks past 600 (read and pub_f are two raw fields; the wrapper compares the block to the baseline)'
find = @('	CUnsyncedLuaHandle* ulh = CSplitLuaHandle::GetUnsyncedHandle(L);
	ulh->RecvFromSynced(L, args);
	return 0;
')
repl = @('	CUnsyncedLuaHandle* ulh = CSplitLuaHandle::GetUnsyncedHandle(L);
	// ONE FAULT (B27, 24 Sep 2026): past f=600 the message is not delivered now but queued in the unsynced
	// state through its own Script.DelayByFrames(1, RecvFromSynced, args...): RunDelayedFunctions delivers it at
	// the top of the unsynced GameFrame of the next frame, after synced frame f+1 ran.
	if (gs->frameNum > 600 && ulh->IsValid()) {
		lua_State* UL = ulh->GetLuaState();
		const int chkTop = lua_gettop(UL);
		luaL_checkstack(UL, args + 6, __func__);
		lua_getglobal(UL, "Script");
		if (lua_istable(UL, -1)) { lua_getfield(UL, -1, "DelayByFrames"); } else { lua_pushnil(UL); }
		lua_getglobal(UL, "RecvFromSynced");
		if (lua_isfunction(UL, -2) && lua_isfunction(UL, -1)) {
			lua_pushnumber(UL, 1);
			lua_insert(UL, -2);
			LuaUtils::CopyData(UL, L, args);
			const int chkRc = lua_pcall(UL, 2 + args, 0, 0);
			lua_settop(UL, chkTop);
			if (chkRc == 0)
				return 0;
		} else {
			lua_settop(UL, chkTop);
		}
	}
	ulh->RecvFromSynced(L, args);
	return 0;
')
}
