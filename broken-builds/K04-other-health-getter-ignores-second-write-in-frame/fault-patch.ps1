# imported 24 Sep 2026 from <test-session>\broken-builds (the test session's build; same engine source as engine-src, hashes checked);
# expectedExit / expectedKinds rewritten to what the current checker showed when the build was run against it (group A, a-quick-check.tsv).
@{
name = 'K04-other-health-getter-ignores-second-write-in-frame'
file = 'rts\Lua\LuaSyncedRead.cpp'
target = 'headless'
expectedExit = 1
expectedKinds = @('UnitExperience', 'u')
cluster = 'K04: event-time getter values; no deferred-dispatch prerequisite'
collector = 'Existing xpReads in UnitExperience: compare subject height or second-object health over the two deliveries per frame at 4742-4789. Verify callback arguments stay identical and the intended getter field changes.'
find = @('int LuaSyncedRead::GetUnitHealth(lua_State* L)
{
	const CUnit* unit = ParseInLosUnit(L, __func__, 1);
	if (unit == nullptr)
		return 0;

	const UnitDef* ud = unit->unitDef;
	const bool enemyUnit = LuaUtils::IsEnemyUnit(L, unit);

	if (ud->hideDamage && enemyUnit) {
		lua_pushnil(L);
		lua_pushnil(L);
		lua_pushnil(L);
	} else if (!enemyUnit || (ud->decoyDef == nullptr)) {
		lua_pushnumber(L, unit->health);
		lua_pushnumber(L, unit->maxHealth);
		lua_pushnumber(L, unit->paralyzeDamage);
	} else {
		const float scale = (ud->decoyDef->health / ud->health);
		lua_pushnumber(L, scale * unit->health);
		lua_pushnumber(L, scale * unit->maxHealth);
		lua_pushnumber(L, scale * unit->paralyzeDamage);
	}
	lua_pushnumber(L, unit->captureProgress);
	lua_pushnumber(L, unit->buildProgress);
	return 5;
}')
repl = @('int LuaSyncedRead::GetUnitHealth(lua_State* L)
{
	const CUnit* unit = ParseInLosUnit(L, __func__, 1);
	if (unit == nullptr)
		return 0;
	// ONE FAULT: an unsynced getter reuses its first value within a simulation
	// frame, ignoring later writes. Dispatch order and callback arguments remain stock.
	float observed = unit->health;
	if (!CLuaHandle::GetHandleSynced(L)) {
		static std::vector<std::pair<int, float>> remembered;
		if (unit->id >= remembered.size()) remembered.resize(unit->id + 1, {-1, 0.0f});
		auto& value = remembered[unit->id];
		if (value.first != gs->frameNum) value = {gs->frameNum, observed};
		observed = value.second;
	}


	const UnitDef* ud = unit->unitDef;
	const bool enemyUnit = LuaUtils::IsEnemyUnit(L, unit);

	if (ud->hideDamage && enemyUnit) {
		lua_pushnil(L);
		lua_pushnil(L);
		lua_pushnil(L);
	} else if (!enemyUnit || (ud->decoyDef == nullptr)) {
		lua_pushnumber(L, observed);
		lua_pushnumber(L, unit->maxHealth);
		lua_pushnumber(L, unit->paralyzeDamage);
	} else {
		const float scale = (ud->decoyDef->health / ud->health);
		lua_pushnumber(L, scale * observed);
		lua_pushnumber(L, scale * unit->maxHealth);
		lua_pushnumber(L, scale * unit->paralyzeDamage);
	}
	lua_pushnumber(L, unit->captureProgress);
	lua_pushnumber(L, unit->buildProgress);
	return 5;
}')
}
