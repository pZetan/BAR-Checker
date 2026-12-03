# imported 24 Sep 2026 from <test-session>\broken-builds (the test session's build; same engine source as engine-src, hashes checked);
# expectedExit / expectedKinds rewritten to what the current checker showed when the build was run against it (group A, a-quick-check.tsv).
@{
name = 'K02-experience-new-argument-uses-old-value'
file = 'rts\Lua\LuaHandle.cpp'
target = 'headless'
expectedKinds = @('UnitExperience')
expectedExit = 1
# (27 Sep 2026: the repeated expectedKinds key removed - a repeated key broke the hashtable literal and the sweep judged this case with the defaults) expectedKinds = @('UnitExperience')
cluster = 'K02: independent value/timing obligation'
collector = 'Require the intended raw field/window difference; unrelated failures do not qualify this case.'
find = @('void CLuaHandle::UnitExperience(const CUnit* unit, float oldExperience)
{
	RECOIL_DETAILED_TRACY_ZONE;
	LUA_CALL_IN_CHECK(L);
	luaL_checkstack(L, 8, __func__);

	const LuaUtils::ScopedDebugTraceBack traceBack(L);

	static const LuaHashString cmdStr(__func__);
	if (!cmdStr.GetGlobalFunc(L))
		return;

	lua_pushnumber(L, unit->id);
	lua_pushnumber(L, unit->unitDef->id);
	lua_pushnumber(L, unit->team);
	lua_pushnumber(L, unit->experience);
	lua_pushnumber(L, oldExperience);

	// call the routine
	RunCallInTraceback(L, cmdStr, 5, 0, traceBack.GetErrFuncIdx(), false);
}')
repl = @('void CLuaHandle::UnitExperience(const CUnit* unit, float oldExperience)
{
	RECOIL_DETAILED_TRACY_ZONE;
	LUA_CALL_IN_CHECK(L);
	luaL_checkstack(L, 8, __func__);

	const LuaUtils::ScopedDebugTraceBack traceBack(L);

	static const LuaHashString cmdStr(__func__);
	if (!cmdStr.GetGlobalFunc(L))
		return;

	lua_pushnumber(L, unit->id);
	lua_pushnumber(L, unit->unitDef->id);
	lua_pushnumber(L, unit->team);
	lua_pushnumber(L, GetHandleSynced(L) ? unit->experience : oldExperience);
	lua_pushnumber(L, oldExperience);

	// call the routine
	RunCallInTraceback(L, cmdStr, 5, 0, traceBack.GetErrFuncIdx(), false);
}')
}
