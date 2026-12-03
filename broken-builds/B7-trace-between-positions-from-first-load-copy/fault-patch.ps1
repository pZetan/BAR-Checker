# B7 / C2-DIRECT, TraceRayGroundBetweenPositions (review row 42, 30 Sep 2026): the ground trace's length answered from a
# copy taken at the process's first trace of the same ray (per synced / unsynced handle) and kept across the in-process
# reload: the second game (another map) reads the first map's trace in the synced 'dg' column. (The unsynced 'dgu' line
# is the paused END read since 30 Sep 2026 - unsynced against synced of the same frame - and both handles keep the same
# first-load copy, so it stays equal: the catch is the synced column.)
@{
name = 'B7-trace-between-positions-from-first-load-copy'
file = 'rts\Lua\LuaSyncedRead.cpp'
target = 'headless'
expectedExit = 1
expectedKinds = @('dg')   # MEASURED 30 Sep 2026, runs-v3/20260930-154541-quick: '#B S 0 ##2' .. dg=26 over the 13 second-game S blocks; dgu equal (see above)
cluster = 'B7 / C2-DIRECT: a direct getter (TraceRayGroundBetweenPositions) answered from a copy taken at the first load'
collector = 'the synced ''dg'' column of the second game''s checkpoints'
find = @('int LuaSyncedRead::TraceRayGroundBetweenPositions(lua_State* L)
{
	const float3 start (luaL_checkfloat(L, 1), luaL_checkfloat(L, 2), luaL_checkfloat(L, 3));
	const float3 end (luaL_checkfloat(L, 4), luaL_checkfloat(L, 5), luaL_checkfloat(L, 6));
	const bool testWater = luaL_optboolean(L, 7, true);

	const auto [dir, length] = (end - start).GetNormalized();

	return TraceRayGroundImpl(L, start, dir, length, testWater);
}
')
repl = @('#include <map>
#include <tuple>
#include <array>
#include "Sim/Misc/GlobalSynced.h"
int LuaSyncedRead::TraceRayGroundBetweenPositions(lua_State* L)
{
	const float3 start (luaL_checkfloat(L, 1), luaL_checkfloat(L, 2), luaL_checkfloat(L, 3));
	const float3 end (luaL_checkfloat(L, 4), luaL_checkfloat(L, 5), luaL_checkfloat(L, 6));
	const bool testWater = luaL_optboolean(L, 7, true);

	const auto [dir, length] = (end - start).GetNormalized();

	// ONE FAULT (B7 / C2-DIRECT, TraceRayGroundBetweenPositions, 30 Sep 2026): the ray length answered from a copy taken at the
	// process''s first trace of the same ray (per synced / unsynced handle), kept across the in-process reload
	static std::map<std::tuple<float, float, float, float, float, float, float, bool, bool>, float> chkCopy;
	const bool chkSynced = CLuaHandle::GetHandleSynced(L);
	const auto chkKey = std::make_tuple(start.x, start.y, start.z, dir.x, dir.y, dir.z, (float) length, testWater, chkSynced);
	auto chkIt = chkCopy.find(chkKey);
	if (chkIt == chkCopy.end())
		chkIt = chkCopy.emplace(chkKey, CGround::LineGroundWaterCol(start, dir, length, testWater, chkSynced)).first;
	const float rayLength = chkIt->second;
	if (rayLength == -1.0f)
		return 0;
	const auto collisionSpot = start + dir * rayLength;
	lua_pushnumber(L, rayLength);
	lua_pushnumber(L, collisionSpot.x);
	lua_pushnumber(L, collisionSpot.y);
	lua_pushnumber(L, collisionSpot.z);
	return 4;
}
')
}
