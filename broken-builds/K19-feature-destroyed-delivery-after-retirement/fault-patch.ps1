# imported 24 Sep 2026 from <test-session>\broken-builds (the test session's build; same engine source as engine-src, hashes checked);
# expectedExit / expectedKinds rewritten to what the current checker showed when the build was run against it (group A, a-quick-check.tsv).
@{
name = 'K19-feature-destroyed-delivery-after-retirement'
file = 'rts\Lua\LuaHandle.cpp'
target = 'spring'
expectedKinds = @('Console')
expectedExit = 1
needsFullMatrix = $true
# (27 Sep 2026: the repeated expectedKinds key removed - a repeated key broke the hashtable literal and the sweep judged this case with the defaults) expectedKinds = @('Console')
cluster = 'K19: stock widgets read expired feature state inside deferred delivery'
collector = 'Require raw gui2 widget errors/removals caused by FeatureDestroyed after retirement. Changed event ordering alone does not qualify the widget-error mechanism. Both saved arguments must equal their original event values.'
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
}','void CLuaHandle::FeatureDestroyed(const CFeature* feature)
{')
repl = @('namespace {
	struct SavedFeatureDelivery { CLuaHandle* owner; int feature, allyTeam; };
	std::vector<SavedFeatureDelivery> savedFeatureDeliveries;
}
bool CLuaHandle::devMode = false;','void CLuaHandle::KillLua(bool inFreeHandler)
{
	savedFeatureDeliveries.erase(std::remove_if(savedFeatureDeliveries.begin(),
		savedFeatureDeliveries.end(), [this](const auto& d) { return d.owner == this; }),
		savedFeatureDeliveries.end());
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
		auto pending = std::move(savedFeatureDeliveries);
		savedFeatureDeliveries.clear();
		for (const auto& d : pending) {
			if (d.owner != this) { savedFeatureDeliveries.push_back(d); continue; }
			const LuaUtils::ScopedDebugTraceBack traceBack(L);
			static const LuaHashString eventName("FeatureDestroyed");
			if (!eventName.GetGlobalFunc(L)) continue;
			lua_pushnumber(L, d.feature);
			lua_pushnumber(L, d.allyTeam);
			RunCallInTraceback(L, eventName, 2, 0, traceBack.GetErrFuncIdx(), false);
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
}','void CLuaHandle::FeatureDestroyed(const CFeature* feature)
{
	// ONE FAULT: delivery reads a later live world after object retirement.
	// Preserve both event arguments and never retain a CFeature pointer.
	if (name == "LuaUI") {
		savedFeatureDeliveries.push_back({this, feature->id, feature->allyteam});
		return;
	}
')
}
