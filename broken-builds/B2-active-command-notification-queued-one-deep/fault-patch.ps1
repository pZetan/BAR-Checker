# B2 / K09 (24 Sep 2026): past frame 300 LuaUI's ActiveCommandChanged is queued one deep - the notification held from
# the previous change is delivered now, the current one waits for the next change - so a synchronous request
# (Spring.SetActiveCommand) returns before its own notification lands. Inside the widget's fence the base delivers
# 'move' (10 14) and then nil; this build delivers only the 'move' notification inside the fence (at the second
# request) and the nil never before the quit. Gated at 300 for gui2 (ends at 360).
@{
name = 'B2-active-command-notification-queued-one-deep'
file = 'rts\Lua\LuaHandle.cpp'
target = 'spring'
expectedExit = 1
expectedKinds = @('k09-in')   # record kinds this build must move, copied from the FAIL line's kinds: part
# MEASURED 24 Sep 2026: -Mode check -GuiExe spring-broken.exe (stock headless legs), runs-v3/20260924-2304xx-check against the b7fix
# pin: "gui2: FAIL - block 'chk_results_ui|#B EV 360' differs [1 differ, 0 missing, 0 extra of 63] kinds: chk_results_ui[k09-in=1]",
# OVERALL FAIL 113.6 s: only the 'move' notification lands inside the fence, the nil one never before the quit.
cluster = 'B2 / K09 and B10 / C2-REQUEST: a synchronous request returns before its own notification (queued one deep)'
collector = 'the fence in gui2''s f=360 EV block: ''k09 begin'' ... ''k09 end'' with the ''k09-in ActiveCommandChanged'' lines between them (base: 10 14, then nil nil)'
find = @('	if (cmdDesc) {
		lua_pushnumber(L, cmdDesc->id);
		lua_pushnumber(L, cmdDesc->type);

		// call the function
		RunCallIn(L, cmdStr, 2, 0);
	} else {
		RunCallIn(L, cmdStr, 0, 0);
	}
')
repl = @('	// ONE FAULT (B2 / K09, 24 Sep 2026): queued one deep for LuaUI past frame 300 (see the case header)
	static bool chkHas = false, chkNull = true;
	static int chkId = 0, chkType = 0;
	if (!GetHandleSynced(L) && GetName() == "LuaUI" && gs->frameNum > 300) {
		const bool has = chkHas, wasNull = chkNull;
		const int id = chkId, type = chkType;
		chkHas = true; chkNull = (cmdDesc == nullptr);
		if (cmdDesc) { chkId = cmdDesc->id; chkType = cmdDesc->type; }
		if (!has)
			return;
		if (wasNull) {
			RunCallIn(L, cmdStr, 0, 0);
		} else {
			lua_pushnumber(L, id);
			lua_pushnumber(L, type);
			RunCallIn(L, cmdStr, 2, 0);
		}
		return;
	}
	if (cmdDesc) {
		lua_pushnumber(L, cmdDesc->id);
		lua_pushnumber(L, cmdDesc->type);

		// call the function
		RunCallIn(L, cmdStr, 2, 0);
	} else {
		RunCallIn(L, cmdStr, 0, 0);
	}
')
}
