# B7 / C2-DIRECT, GetAllyTeamStartBox (review row 44, 30 Sep 2026): the start box answered from a copy taken at the process's
# first read of the ally team and kept across the in-process reload: the second game (another map, other box extents)
# reads the first map's box in its 'dg' columns.
@{
name = 'B7-ally-start-box-from-first-load-copy'
file = 'rts\Lua\LuaSyncedRead.cpp'
target = 'headless'
expectedExit = 1
expectedKinds = @('dg')   # MEASURED 30 Sep 2026 (quick, h1): runs-v3/20260930-110819-quick FAIL, kinds chk_results[dg=52] alone
cluster = 'B7 / C2-DIRECT: a direct getter (GetAllyTeamStartBox) answered from a copy taken at the first load'
collector = 'the ''dg'' column line of the second game''s checkpoints'
find = @('int LuaSyncedRead::GetAllyTeamStartBox(lua_State* L)
{
	const unsigned int allyTeamID = luaL_checkint(L, 1);

	if (!teamHandler.IsValidAllyTeam(allyTeamID))
		return 0;

	const AllyTeam& allyTeam = teamHandler.GetAllyTeam(allyTeamID);
	const float xmin = (mapDims.mapx * SQUARE_SIZE) * allyTeam.startRectLeft;
	const float zmin = (mapDims.mapy * SQUARE_SIZE) * allyTeam.startRectTop;
	const float xmax = (mapDims.mapx * SQUARE_SIZE) * allyTeam.startRectRight;
	const float zmax = (mapDims.mapy * SQUARE_SIZE) * allyTeam.startRectBottom;

	lua_pushnumber(L, xmin);
	lua_pushnumber(L, zmin);
	lua_pushnumber(L, xmax);
	lua_pushnumber(L, zmax);
	return 4;
}
')
repl = @('#include <map>
#include <tuple>
#include <array>
#include "Sim/Misc/GlobalSynced.h"
int LuaSyncedRead::GetAllyTeamStartBox(lua_State* L)
{
	const unsigned int allyTeamID = luaL_checkint(L, 1);

	if (!teamHandler.IsValidAllyTeam(allyTeamID))
		return 0;

	const AllyTeam& allyTeam = teamHandler.GetAllyTeam(allyTeamID);
	const float xmin = (mapDims.mapx * SQUARE_SIZE) * allyTeam.startRectLeft;
	const float zmin = (mapDims.mapy * SQUARE_SIZE) * allyTeam.startRectTop;
	const float xmax = (mapDims.mapx * SQUARE_SIZE) * allyTeam.startRectRight;
	const float zmax = (mapDims.mapy * SQUARE_SIZE) * allyTeam.startRectBottom;

	// ONE FAULT (B7 / C2-DIRECT, GetAllyTeamStartBox, 30 Sep 2026): the box answered from a copy taken at the process''s first
	// read of the ally team, kept across the in-process reload
	static std::map<unsigned int, std::array<float, 4>> chkCopy;
	auto it = chkCopy.find(allyTeamID);
	if (it == chkCopy.end())
		it = chkCopy.emplace(allyTeamID, std::array<float, 4>{ xmin, zmin, xmax, zmax }).first;
	lua_pushnumber(L, it->second[0]);
	lua_pushnumber(L, it->second[1]);
	lua_pushnumber(L, it->second[2]);
	lua_pushnumber(L, it->second[3]);
	return 4;
}
')
}
