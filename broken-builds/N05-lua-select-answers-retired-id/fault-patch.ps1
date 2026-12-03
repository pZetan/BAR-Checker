# Review row 24, N05 (the operator's ruling 36, 1 Oct 2026): a unit that dies while selected or in a control group must not
# come back through a Lua select. The engine's way in is LuaUnsyncedCtrl::SelectUnit (LuaUnsyncedCtrl.cpp:1515): the
# selection cleared, the id resolved through the unit handler (ParseSelectUnit -> ParseRawUnit -> unitHandler.GetUnit) and
# the unit added with its death dependence (CSelectedUnitsHandler::AddUnit, SelectedUnitsHandler.cpp:391); a retired id
# resolves to nothing and the call ends with the selection empty. THIS BUILD keeps the caller's id when no unit answers it:
# the raw set becomes that id, and the next consumer that walks the raw set dereferences the empty slot (measured: the
# cursor's default-command read, CSelectedUnitsHandler::GetDefaultCmd, on h1; the gui legs' Draw walks it every frame). The checker's
# churn passes the lowest retired id it selected earlier through Spring.SelectUnit at the end of every tick from 180
# (chk3_oracle.lua, 'fifth step'; the read 'lsel' of its n05 line is the record arm, written before the crash). The
# table forms (Spring.SelectUnitArray / SelectUnitMap) and the deselects are as before. Fires: the infolog line
# '[chk-n05] lua-select answered retired unit <id> at frame <f>' on the leg's console.
@{
name = 'N05-lua-select-answers-retired-id'
file = 'rts\Lua\LuaUnsyncedCtrl.cpp'
target = 'headless'
expectedExit = 1
expectedKinds = @()   # a crash case. MEASURED 1 Oct 2026, -Mode quick, runs-v3/20261001-185509-quick: FAIL-EXIT(-1003); '[chk-n05] lua-select answered retired unit' 79 times on h1 (frames 180-960, once per tick); the n05 lines read 'lsel <id>' from 180 (the record arm); the access violation at frame 960 in CSelectedUnitsHandler::GetDefaultCmd (SelectedUnitsHandler.cpp:884, the empty slot as the selection's leader) from CGuiHandler::SetCursorIcon - the first consumer to walk the raw set while the retired id was in it: until team 0's death the tick's own 'group gid' (SelectGroup -> ClearSelected) dropped the id again within the tick; from the first tick whose group was empty (the command then selects nothing) the id stayed and the next Update's cursor read dereferenced it
cluster = 'N05: a retired unit answered to a Lua select'
collector = "the exit code (the empty slot dereferenced by CSelectedUnitsHandler::GetDefaultCmd); the n05 lines' 'lsel' read is the record written before it"
requiredLeg = 'h1'
find = @('	CUnit* const unit = ParseSelectUnit(L, __func__, 1);
	if (unit == nullptr)
		return 0;

	selectedUnitsHandler.AddUnit(unit);

	return 0;
}
')
repl = @('	CUnit* const unit = ParseSelectUnit(L, __func__, 1);
	if (unit == nullptr) {
		// ONE FAULT (review row 24, N05; the operator''s ruling 36, 1 Oct 2026): the Lua select keeps the caller''s id when
		// no unit answers it - the selection, just cleared, becomes that id, by id - and the next consumer of the raw set
		// (GetAvailableCommands; the gui leg''s Draw) resolves the empty slot. The table forms and the deselect are as before.
		const int unitID = lua_toint(L, 1);
		if (unitID >= 0 && unitID < static_cast<int>(unitHandler.MaxUnits()) && unitHandler.GetUnit(unitID) == nullptr) {
			selectedUnitsHandler.selectedUnits.insert(unitID);
			LOG_L(L_WARNING, "[chk-n05] lua-select answered retired unit %d at frame %d", unitID, gs->frameNum);
		}
		return 0;
	}

	selectedUnitsHandler.AddUnit(unit);

	return 0;
}
')
}
