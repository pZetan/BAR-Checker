# imported 24 Sep 2026 from <test-session>\broken-builds (the test session's build; same engine source as engine-src, hashes checked);
# expectedExit / expectedKinds rewritten to what the current checker showed when the build was run against it (group A, a-quick-check.tsv).
@{
name = 'K05-unsynced-gadget-world-position-view-frozen'
file = 'rts\Lua\LuaSyncedRead.cpp'
target = 'headless'
expectedKinds = @('u')
expectedExit = 1
# (27 Sep 2026: the repeated expectedKinds key removed - a repeated key broke the hashtable literal and the sweep judged this case with the defaults) expectedKinds = @('u')
cluster = 'K05: RecvFromSynced whole-world reads use a stale unsynced gadget view'
collector = 'Existing U world projection called by onS1 after RecvFromSynced. Require its recorded positions to differ while S and saved messages remain unchanged. This is separate from SYNCED proxy-table reads and LuaUI event getters.'
find = @('int LuaSyncedRead::GetUnitPosition(lua_State* L)
{
	return (GetSolidObjectPosition(L, ParseUnit(L, __func__, 1), false));
}')
repl = @('int LuaSyncedRead::GetUnitPosition(lua_State* L)
{
	const CUnit* unit = ParseUnit(L, __func__, 1);
	const int top = lua_gettop(L);
	const int count = GetSolidObjectPosition(L, unit, false);
	if (count < 3 || CLuaHandle::GetHandleSynced(L) || CLuaHandle::GetHandle(L)->GetName() != "LuaRules")
		return count;

	// ONE FAULT: the gadget VM''s base-position view never refreshes after its
	// first read. Registry ownership prevents carrying memory across Lua reload.
	// Callback arguments/order, LuaUI getters, and synced simulation stay stock.
	static char cacheKey;
	lua_pushlightuserdata(L, &cacheKey);
	lua_rawget(L, LUA_REGISTRYINDEX);
	if (lua_isnil(L, -1)) {
		lua_pop(L, 1);
		lua_newtable(L);
		lua_pushlightuserdata(L, &cacheKey);
		lua_pushvalue(L, -2);
		lua_rawset(L, LUA_REGISTRYINDEX);
	}
	const int cache = lua_gettop(L);
	lua_rawgeti(L, cache, unit->id);
	if (lua_isnil(L, -1)) {
		lua_pop(L, 1);
		lua_newtable(L);
		for (int i = 1; i <= 3; ++i) {
			lua_pushvalue(L, top + i);
			lua_rawseti(L, -2, i);
		}
		lua_rawseti(L, cache, unit->id);
	} else {
		for (int i = 1; i <= 3; ++i) {
			lua_rawgeti(L, -1, i);
			lua_replace(L, top + i);
		}
		lua_pop(L, 1);
	}
	lua_pop(L, 1);
	return count;
}')
}
