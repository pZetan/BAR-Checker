# B7 / C2-DIRECT, GetGroundInfo (review row 38, 30 Sep 2026): the terrain type of a square answered from a copy taken at the
# process's first read of that square and kept across the in-process reload (R1-023's second game, on another map, B29):
# the first game reads the same values, the second game's 'dg' columns read the first map's terrain type.
# 30 Sep 2026: second form - the copy keeps the answered index too (the first form's index was a pointer difference
# from a copy outside the terrain-type array, wrong from the first read: proof run 20260930-110235-quick).
@{
name = 'B7-ground-info-from-first-load-copy'
file = 'rts\Lua\LuaSyncedRead.cpp'
target = 'headless'
expectedExit = 1
expectedKinds = @('dg')   # MEASURED 30 Sep 2026 (quick, h1): runs-v3/20260930-113914-quick FAIL, kinds chk_results[dg=52] alone
cluster = 'B7 / C2-DIRECT: a direct getter (GetGroundInfo) answered from a copy taken at the first load'
collector = 'the ''dg'' column line of the second game''s checkpoints (synced S and unsynced U blocks)'
find = @('int LuaSyncedRead::GetGroundInfo(lua_State* L)
{
	const float x = luaL_checkfloat(L, 1);
	const float z = luaL_checkfloat(L, 2);

	const int ix = std::clamp(x, 0.0f, float3::maxxpos) / (SQUARE_SIZE * 2);
	const int iz = std::clamp(z, 0.0f, float3::maxzpos) / (SQUARE_SIZE * 2);

	const int maxIndex = (mapDims.hmapx * mapDims.hmapy) - 1;
	const int sqrIndex = std::min(maxIndex, (mapDims.hmapx * iz) + ix);
	const int  ttIndex = readMap->GetTypeMapSynced()[sqrIndex];

	assert(ttIndex < CMapInfo::NUM_TERRAIN_TYPES);
	assert(lua_gettop(L) == 2);

	// LuaMetalMap::GetMetalAmount uses absolute indexing,
	// replace the top two elements (x and z) by ix and iz
	lua_pop(L, 2);
	lua_pushnumber(L, ix);
	lua_pushnumber(L, iz);

	return (PushTerrainTypeData(L, &mapInfo->terrainTypes[ttIndex], true));
}
')
repl = @('#include <map>
#include <tuple>
#include <array>
#include "Sim/Misc/GlobalSynced.h"
int LuaSyncedRead::GetGroundInfo(lua_State* L)
{
	const float x = luaL_checkfloat(L, 1);
	const float z = luaL_checkfloat(L, 2);

	const int ix = std::clamp(x, 0.0f, float3::maxxpos) / (SQUARE_SIZE * 2);
	const int iz = std::clamp(z, 0.0f, float3::maxzpos) / (SQUARE_SIZE * 2);

	const int maxIndex = (mapDims.hmapx * mapDims.hmapy) - 1;
	const int sqrIndex = std::min(maxIndex, (mapDims.hmapx * iz) + ix);
	const int  ttIndex = readMap->GetTypeMapSynced()[sqrIndex];

	assert(ttIndex < CMapInfo::NUM_TERRAIN_TYPES);
	assert(lua_gettop(L) == 2);

	// LuaMetalMap::GetMetalAmount uses absolute indexing,
	// replace the top two elements (x and z) by ix and iz
	lua_pop(L, 2);
	lua_pushnumber(L, ix);
	lua_pushnumber(L, iz);

	// ONE FAULT (B7 / C2-DIRECT, GetGroundInfo, 30 Sep 2026): the terrain type answered from a copy taken at the process''s first
	// read of the square - kept across the in-process reload, so the second game (another map) reads the first map''s type
	// (the copy keeps the whole answer, the index the first read gave included)
	static std::map<std::pair<int, int>, std::pair<int, CMapInfo::TerrainType>> chkCopy;
	auto it = chkCopy.find(std::make_pair(ix, iz));
	if (it == chkCopy.end())
		it = chkCopy.emplace(std::make_pair(ix, iz), std::make_pair(ttIndex, mapInfo->terrainTypes[ttIndex])).first;
	const CMapInfo::TerrainType* tt = &it->second.second;
	lua_pushinteger(L, it->second.first);
	lua_pushsstring(L, tt->name);
	LuaMetalMap::GetMetalAmount(L);
	lua_pushnumber(L, tt->hardness);
	lua_pushnumber(L, tt->tankSpeed);
	lua_pushnumber(L, tt->kbotSpeed);
	lua_pushnumber(L, tt->hoverSpeed);
	lua_pushnumber(L, tt->shipSpeed);
	lua_pushboolean(L, tt->receiveTracks);
	return 9;
}
')
}
