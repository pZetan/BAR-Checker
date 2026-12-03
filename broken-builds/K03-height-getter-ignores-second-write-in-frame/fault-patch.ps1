# imported 24 Sep 2026 from <test-session>\broken-builds (the test session's build; same engine source as engine-src, hashes checked);
# expectedExit / expectedKinds rewritten to what the current checker showed when the build was run against it (group A, a-quick-check.tsv).
@{
name = 'K03-height-getter-ignores-second-write-in-frame'
file = 'rts\Lua\LuaSyncedRead.cpp'
target = 'headless'
expectedKinds = @('UnitExperience')
expectedExit = 1
# (27 Sep 2026: the repeated expectedKinds key removed - a repeated key broke the hashtable literal and the sweep judged this case with the defaults) expectedKinds = @('UnitExperience')
cluster = 'K03: event-time getter values; no deferred-dispatch prerequisite'
collector = 'Existing xpReads in UnitExperience: compare subject height or second-object health over the two deliveries per frame at 4742-4789. Verify callback arguments stay identical and the intended getter field changes.'
find = @('int LuaSyncedRead::GetUnitHeight(lua_State* L)
{
	const CUnit* unit = ParseTypedUnit(L, __func__, 1);
	if (unit == nullptr)
		return 0;

	lua_pushnumber(L, unit->height);
	return 1;
}')
repl = @('int LuaSyncedRead::GetUnitHeight(lua_State* L)
{
	const CUnit* unit = ParseTypedUnit(L, __func__, 1);
	if (unit == nullptr)
		return 0;
	// ONE FAULT: an unsynced getter reuses its first value within a simulation
	// frame, ignoring later writes. Dispatch order and callback arguments remain stock.
	float observed = unit->height;
	if (!CLuaHandle::GetHandleSynced(L)) {
		static std::vector<std::pair<int, float>> remembered;
		if (unit->id >= remembered.size()) remembered.resize(unit->id + 1, {-1, 0.0f});
		auto& value = remembered[unit->id];
		if (value.first != gs->frameNum) value = {gs->frameNum, observed};
		observed = value.second;
	}


	lua_pushnumber(L, observed);
	return 1;
}')
}
