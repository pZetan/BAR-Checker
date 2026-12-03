# imported 24 Sep 2026 from <test-session>\broken-builds (the test session's build; same engine source as engine-src, hashes checked);
# expectedExit / expectedKinds rewritten to what the current checker showed when the build was run against it (group A, a-quick-check.tsv).
@{
name = 'K03-experience-getters-read-later-live-world'
file = 'rts\Lua\LuaHandle.cpp'
target = 'headless'
expectedKinds = @('UnitExperience')
expectedExit = 1
# (27 Sep 2026: the repeated expectedKinds key removed - a repeated key broke the hashtable literal and the sweep judged this case with the defaults) expectedKinds = @('UnitExperience')
cluster = 'K03/K04: arguments preserved, getters read later state'
collector = 'Late Gaia UnitExperience pairs must retain identical five callback arguments; intended subject/second-object getter fields must differ.'
find = @('bool CLuaHandle::devMode = false;','void CLuaHandle::KillLua(bool inFreeHandler)
{','void CLuaHandle::GameFrame(int frameNum)
{
	RECOIL_DETAILED_TRACY_ZONE;
	if (killMe) {
		const std::string msg = GetName() + ((!killMsg.empty())? ": " + killMsg: "");

		LOG("[%s] disabled %s", __func__, msg.c_str());
		delete this;
		return;
	}

	RunDelayedFunctions(frameNum);

	LUA_CALL_IN_CHECK(L);
	luaL_checkstack(L, 4, __func__);

	const LuaUtils::ScopedDebugTraceBack traceBack(L);

	static const LuaHashString cmdStr(__func__);

	if (!cmdStr.GetGlobalFunc(L))
		return;

	lua_pushnumber(L, frameNum);

	// call the routine
	RunCallInTraceback(L, cmdStr, 1, 0, traceBack.GetErrFuncIdx(), false);
}','void CLuaHandle::UnitExperience(const CUnit* unit, float oldExperience)
{')
repl = @('namespace {
	struct SavedExperienceDelivery {
		CLuaHandle* owner;
		int unit, definition, team;
		float experience, previous;
	};
	std::vector<SavedExperienceDelivery> savedExperienceDeliveries;
}
bool CLuaHandle::devMode = false;','void CLuaHandle::KillLua(bool inFreeHandler)
{
	// Retiring a handle must not deliver old callbacks to a new incarnation.
	savedExperienceDeliveries.erase(std::remove_if(savedExperienceDeliveries.begin(),
		savedExperienceDeliveries.end(), [this](const auto& d) { return d.owner == this; }),
		savedExperienceDeliveries.end());
','void CLuaHandle::GameFrame(int frameNum)
{
	RECOIL_DETAILED_TRACY_ZONE;
	if (killMe) {
		const std::string msg = GetName() + ((!killMsg.empty())? ": " + killMsg: "");

		LOG("[%s] disabled %s", __func__, msg.c_str());
		delete this;
		return;
	}

	RunDelayedFunctions(frameNum);
	if (name == "LuaUI") {
		auto pending = std::move(savedExperienceDeliveries);
		savedExperienceDeliveries.clear();
		for (const auto& d : pending) {
			if (d.owner != this) { savedExperienceDeliveries.push_back(d); continue; }
			const LuaUtils::ScopedDebugTraceBack traceBack(L);
			static const LuaHashString eventName("UnitExperience");
			if (!eventName.GetGlobalFunc(L)) continue;
			lua_pushnumber(L, d.unit);
			lua_pushnumber(L, d.definition);
			lua_pushnumber(L, d.team);
			lua_pushnumber(L, d.experience);
			lua_pushnumber(L, d.previous);
			RunCallInTraceback(L, eventName, 5, 0, traceBack.GetErrFuncIdx(), false);
		}
	}


	LUA_CALL_IN_CHECK(L);
	luaL_checkstack(L, 4, __func__);

	const LuaUtils::ScopedDebugTraceBack traceBack(L);

	static const LuaHashString cmdStr(__func__);

	if (!cmdStr.GetGlobalFunc(L))
		return;

	lua_pushnumber(L, frameNum);

	// call the routine
	RunCallInTraceback(L, cmdStr, 1, 0, traceBack.GetErrFuncIdx(), false);
}','void CLuaHandle::UnitExperience(const CUnit* unit, float oldExperience)
{
	if (name == "LuaUI") {
		savedExperienceDeliveries.push_back({this, unit->id, unit->unitDef->id,
			unit->team, unit->experience, oldExperience});
		return;
	}
')
}
