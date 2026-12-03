# Review row 6 / B23 (30 Sep 2026): GetUnitSelfDTime and GetUnitCmdDescs read inside the delivered callin. The base answers
# both from the live unit (LuaSyncedRead.cpp GetUnitSelfDTime: unit->selfDCountdown; GetUnitCmdDescs: the command AI's
# possible commands). THIS BUILD, for an unsynced handle, keeps the first value read in a simulation frame per unit and
# answers every later read of that frame from it - the frame-start copy of a port that snapshots the unit for its queued
# callins. The checker's scene ('xp-callin-reads', 4742-4789: the countdown toggled on and the description edited before
# the first UnitExperience event of the frame, the countdown off and the description edited again before the second;
# the widget's xpReads inside widget:UnitExperience) reads the frame's second values on the base and the first ones here:
# the 'UnitExperience' lines of the EV blocks (every leg but gui2).
@{
name = 'B23-selfd-and-cmddesc-reads-keep-first-value-in-frame'
file = 'rts\Lua\LuaSyncedRead.cpp'
target = 'headless'
expectedExit = 1
expectedKinds = @('UnitExperience')   # MEASURED 30 Sep 2026, runs-v3/20260930-180908-quick: h1 'FAIL - block chk_results_ui|#B EV 4800' UnitExperience=768 (the xp-callin-reads lines of 4742-4789 carry the frame's first values); no other kind moved
cluster = 'B23: getters inside a queued callin - the self-D countdown and the command descriptions from a frame-start copy'
collector = "the widget's 'UnitExperience ... B <reads>' lines (sd, the description's name and first param) at 4742-4789"
find = @('int LuaSyncedRead::GetUnitSelfDTime(lua_State* L)
{
	const CUnit* unit = ParseAllyUnit(L, __func__, 1);
	if (unit == nullptr)
		return 0;

	lua_pushnumber(L, unit->selfDCountdown);
	return 1;
}
',
'	lua_createtable(L, endIndex - startIndex, 0);
	int count = 1;
	for (int i = startIndex; i <= endIndex; i++) {
		LuaUtils::PushCommandDesc(L, *cmdDescs[i]);
		lua_rawseti(L, -2, count++);
	}

	return 1;
')
repl = @('int LuaSyncedRead::GetUnitSelfDTime(lua_State* L)
{
	const CUnit* unit = ParseAllyUnit(L, __func__, 1);
	if (unit == nullptr)
		return 0;

	// ONE FAULT (B23, 30 Sep 2026): an unsynced getter keeps its first value within a simulation frame
	int observed = unit->selfDCountdown;
	if (!CLuaHandle::GetHandleSynced(L)) {
		static std::vector<std::pair<int, int>> remembered;
		if (unit->id >= remembered.size()) remembered.resize(unit->id + 1, {-1, 0});
		auto& value = remembered[unit->id];
		if (value.first != gs->frameNum) value = {gs->frameNum, observed};
		observed = value.second;
	}
	lua_pushnumber(L, observed);
	return 1;
}
',
'	lua_createtable(L, endIndex - startIndex, 0);
	int count = 1;
	// ONE FAULT (B23, 30 Sep 2026): an unsynced handle reads the command descriptions copied at the first read of the frame
	if (!CLuaHandle::GetHandleSynced(L)) {
		static std::vector<std::pair<int, std::vector<SCommandDescription>>> remembered;
		if (unit->id >= remembered.size()) remembered.resize(unit->id + 1, {-1, {}});
		auto& entry = remembered[unit->id];
		if (entry.first != gs->frameNum) {
			entry.first = gs->frameNum;
			entry.second.clear();
			for (const SCommandDescription* cd : cmdDescs) entry.second.push_back(*cd);
		}
		const int lastCopy = (int)entry.second.size() - 1;
		for (int i = startIndex; i <= endIndex && i <= lastCopy; i++) {
			LuaUtils::PushCommandDesc(L, entry.second[i]);
			lua_rawseti(L, -2, count++);
		}
		return 1;
	}
	for (int i = startIndex; i <= endIndex; i++) {
		LuaUtils::PushCommandDesc(L, *cmdDescs[i]);
		lua_rawseti(L, -2, count++);
	}

	return 1;
')
}
