# B7 / C2-DIRECT, TraceRayGroundInDirection (review row 41, 30 Sep 2026): the ground trace's length answered from a
# copy taken at the process's first trace of the same ray (per synced / unsynced handle) and kept across the in-process
# reload: the second game (another map) reads the first map's trace in the synced 'dg' column. (The unsynced 'dgu' line
# is the paused END read since 30 Sep 2026 - unsynced against synced of the same frame - and both handles keep the same
# first-load copy, so it stays equal: the catch is the synced column.)
@{
name = 'B7-trace-in-direction-from-first-load-copy'
file = 'rts\Lua\LuaSyncedRead.cpp'
target = 'headless'
expectedExit = 1
expectedKinds = @('dg')   # MEASURED 30 Sep 2026, runs-v3/20260930-154244-quick: '#B S 0 ##2' .. dg=26 over the 13 second-game S blocks; dgu equal (see above)
cluster = 'B7 / C2-DIRECT: a direct getter (TraceRayGroundInDirection) answered from a copy taken at the first load'
collector = 'the synced ''dg'' column of the second game''s checkpoints'
find = @('int LuaSyncedRead::TraceRayGroundInDirection(lua_State* L)
{
	const float3 pos(luaL_checkfloat(L, 1), luaL_checkfloat(L, 2), luaL_checkfloat(L, 3));
	const auto dir = float3(luaL_checkfloat(L, 4), luaL_checkfloat(L, 5), luaL_checkfloat(L, 6)).Normalize();
	const float maxLen = luaL_optfloat(L, 7, 999999.f);
	const bool testWater = luaL_optboolean(L, 8, true);

	return TraceRayGroundImpl(L, pos, dir, maxLen, testWater);
}
')
repl = @('#include <map>
#include <tuple>
#include <array>
#include "Sim/Misc/GlobalSynced.h"
int LuaSyncedRead::TraceRayGroundInDirection(lua_State* L)
{
	const float3 pos(luaL_checkfloat(L, 1), luaL_checkfloat(L, 2), luaL_checkfloat(L, 3));
	const auto dir = float3(luaL_checkfloat(L, 4), luaL_checkfloat(L, 5), luaL_checkfloat(L, 6)).Normalize();
	const float maxLen = luaL_optfloat(L, 7, 999999.f);
	const bool testWater = luaL_optboolean(L, 8, true);

	// ONE FAULT (B7 / C2-DIRECT, TraceRayGroundInDirection, 30 Sep 2026): the ray length answered from a copy taken at the
	// process''s first trace of the same ray (per synced / unsynced handle), kept across the in-process reload
	static std::map<std::tuple<float, float, float, float, float, float, float, bool, bool>, float> chkCopy;
	const bool chkSynced = CLuaHandle::GetHandleSynced(L);
	const auto chkKey = std::make_tuple(pos.x, pos.y, pos.z, dir.x, dir.y, dir.z, (float) maxLen, testWater, chkSynced);
	auto chkIt = chkCopy.find(chkKey);
	if (chkIt == chkCopy.end())
		chkIt = chkCopy.emplace(chkKey, CGround::LineGroundWaterCol(pos, dir, maxLen, testWater, chkSynced)).first;
	const float rayLength = chkIt->second;
	if (rayLength == -1.0f)
		return 0;
	const auto collisionSpot = pos + dir * rayLength;
	lua_pushnumber(L, rayLength);
	lua_pushnumber(L, collisionSpot.x);
	lua_pushnumber(L, collisionSpot.y);
	lua_pushnumber(L, collisionSpot.z);
	return 4;
}
')
}
