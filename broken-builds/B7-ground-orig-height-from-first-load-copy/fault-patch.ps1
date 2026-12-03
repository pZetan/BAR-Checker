# B7 / C2-DIRECT, GetGroundOrigHeight (review row 40, 30 Sep 2026): the original height answered from a copy taken at the
# process's first read of the point and kept across the in-process reload: the second game (another map) reads the first
# map's original height in its 'dg' columns.
@{
name = 'B7-ground-orig-height-from-first-load-copy'
file = 'rts\Lua\LuaSyncedRead.cpp'
target = 'headless'
expectedExit = 1
expectedKinds = @('dg')   # MEASURED 30 Sep 2026 (quick, h1): runs-v3/20260930-110429-quick FAIL, kinds chk_results[dg=52] alone
cluster = 'B7 / C2-DIRECT: a direct getter (GetGroundOrigHeight) answered from a copy taken at the first load'
collector = 'the ''dg'' column line of the second game''s checkpoints'
find = @('int LuaSyncedRead::GetGroundOrigHeight(lua_State* L)
{
	const float x = luaL_checkfloat(L, 1);
	const float z = luaL_checkfloat(L, 2);
	lua_pushnumber(L, CGround::GetOrigHeight(x, z));
	return 1;
}
')
repl = @('#include <map>
#include <tuple>
#include <array>
#include "Sim/Misc/GlobalSynced.h"
int LuaSyncedRead::GetGroundOrigHeight(lua_State* L)
{
	const float x = luaL_checkfloat(L, 1);
	const float z = luaL_checkfloat(L, 2);
	// ONE FAULT (B7 / C2-DIRECT, GetGroundOrigHeight, 30 Sep 2026): the original height answered from a copy taken at the
	// process''s first read of the point, kept across the in-process reload
	static std::map<std::pair<float, float>, float> chkCopy;
	auto it = chkCopy.find(std::make_pair(x, z));
	if (it == chkCopy.end())
		it = chkCopy.emplace(std::make_pair(x, z), CGround::GetOrigHeight(x, z)).first;
	lua_pushnumber(L, it->second);
	return 1;
}
')
}
