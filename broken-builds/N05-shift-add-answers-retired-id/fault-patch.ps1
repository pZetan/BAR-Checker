# Review row 24, N05 (the operator's ruling 36, 1 Oct 2026): a unit that dies while selected or in a control group must not
# come back through a shift-add. The engine's way in is the append form of Spring.SelectUnitArray / SelectUnitMap
# (LuaUnsyncedCtrl.cpp TableSelectionCommonFunc, 1549: the selection kept, each id resolved through the unit handler -
# ParseSelectUnit -> ParseRawUnit -> unitHandler.GetUnit - and the unit added with its death dependence,
# CSelectedUnitsHandler::AddUnit, SelectedUnitsHandler.cpp:391); a retired id resolves to nothing and is skipped. THIS BUILD
# keeps the caller's id in the append form when no unit answers it - a selection read before the unit's retirement is
# appended as it was, by id - and the next consumer that walks the raw set dereferences the empty slot (measured: the
# cursor's default-command read, CSelectedUnitsHandler::GetDefaultCmd, at the next Update; the gui legs' Draw walks it
# every frame). The checker's
# churn appends every retired id it selected earlier at the end of every tick from 180 (chk3_oracle.lua, the n05 append;
# the read 'sel' of its n05 line is the record arm, written before the crash). The replace form (append false), the
# deselects and the single-unit Spring.SelectUnit are as before. Fires: the infolog line '[chk-n05] shift-add answered
# retired unit <id> at frame <f>' on the leg's console, once per id and tick.
@{
name = 'N05-shift-add-answers-retired-id'
file = 'rts\Lua\LuaUnsyncedCtrl.cpp'
target = 'headless'
expectedExit = 1
expectedKinds = @()   # a crash case. MEASURED 1 Oct 2026, -Mode quick, runs-v3/20261001-185641-quick: FAIL-EXIT(-1003); '[chk-n05] shift-add answered retired unit' 3 times at frame 180 (the tick's three retired ids) on h1; the n05 line of 180 reads them in 'sel' (the record arm); the access violation in the same frame in CSelectedUnitsHandler::GetDefaultCmd (SelectedUnitsHandler.cpp:888) from CGuiHandler::SetCursorIcon at the next Update - the first consumer to walk the raw set
cluster = 'N05: a retired unit answered to a shift-add (the append form of the table select)'
collector = "the exit code (the empty slot dereferenced by CSelectedUnitsHandler::GetDefaultCmd); the n05 lines' 'sel' read is the record written before it"
requiredLeg = 'h1'
find = @('	if (isSelect && !luaL_optboolean(L, 2, false))
		selectedUnitsHandler.ClearSelected();

	for (lua_pushnil(L); lua_next(L, 1); lua_pop(L, 1)) {
		if (!lua_israwnumber(L, unitIndexInTable))
			continue;

		const auto unit = ParseSelectUnit(L, __func__, unitIndexInTable);
		if (unit == nullptr)
			continue;

		isSelect
			? selectedUnitsHandler.AddUnit(unit)
			: selectedUnitsHandler.RemoveUnit(unit)
		;
')
repl = @('	// (the append flag read before the loop, as the engine reads it: inside the loop index 2 is lua_next''s key when no
	// second argument was passed)
	const bool appendForm = isSelect && luaL_optboolean(L, 2, false);
	if (isSelect && !appendForm)
		selectedUnitsHandler.ClearSelected();

	for (lua_pushnil(L); lua_next(L, 1); lua_pop(L, 1)) {
		if (!lua_israwnumber(L, unitIndexInTable))
			continue;

		const auto unit = ParseSelectUnit(L, __func__, unitIndexInTable);
		if (unit == nullptr) {
			// ONE FAULT (review row 24, N05; the operator''s ruling 36, 1 Oct 2026): the append form keeps the caller''s id
			// when no unit answers it - a selection read before the unit''s retirement is appended as it was, by id - and
			// the next consumer of the raw set (GetAvailableCommands; the gui leg''s Draw) resolves the empty slot. The
			// replace form, the deselects and the single-unit Spring.SelectUnit are as before.
			const int unitID = lua_toint(L, unitIndexInTable);
			if (appendForm && unitID >= 0 && unitID < static_cast<int>(unitHandler.MaxUnits()) && unitHandler.GetUnit(unitID) == nullptr) {
				if (selectedUnitsHandler.selectedUnits.insert(unitID).second)
					LOG_L(L_WARNING, "[chk-n05] shift-add answered retired unit %d at frame %d", unitID, gs->frameNum);
			}
			continue;
		}

		isSelect
			? selectedUnitsHandler.AddUnit(unit)
			: selectedUnitsHandler.RemoveUnit(unit)
		;
')
}
