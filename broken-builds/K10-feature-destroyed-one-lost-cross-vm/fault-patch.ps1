# imported 24 Sep 2026 from <test-session>\broken-builds (the test session's build; same engine source as engine-src, hashes checked);
# expectedExit / expectedKinds rewritten to what the current checker showed when the build was run against it (group A, a-quick-check.tsv).
@{
name = 'K10-feature-destroyed-one-lost-cross-vm'
file = 'rts\Lua\LuaHandle.cpp'
target = 'headless'
expectedKinds = @('FeatureDestroyed')
expectedExit = 1
# (27 Sep 2026: the repeated expectedKinds key removed - a repeated key broke the hashtable literal and the sweep judged this case with the defaults) expectedKinds = @('FeatureDestroyed')
cluster = 'K10: exactly one missing notification on one LuaUI delivery route'
collector = 'Existing raw FeatureDestroyed stream. Compare identities/count with the pristine reference; nonzero exit alone does not qualify this case. Route: cross-vm'
find = @('int CLuaHandle::XCall(lua_State* srcState, const char* funcName)
{')
repl = @('int CLuaHandle::XCall(lua_State* srcState, const char* funcName)
{
	// ONE FAULT: lose one notification on this route. Other dispatch route,
	// callback arguments, object state and all subsequent deliveries stay stock.
	static bool lostOne = false;
	if (!lostOne && name == "LuaUI" && srcState != L && std::string(funcName) == "FeatureDestroyed") {
		lostOne = true;
		return 0;
	}
')
}
