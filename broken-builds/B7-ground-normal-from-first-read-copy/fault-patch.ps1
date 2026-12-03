# B7 / C2-DIRECT, GetGroundNormal (review row 39, 30 Sep 2026): the ground normal and slope answered from a copy taken at the
# first read of the point (per synced / unsynced handle), so the terraform block's change at f=360 and the whole-map change
# at f=4530 never reach the reader: the synced 'dg' column and the unsynced 'dgu' line keep the first values.
@{
name = 'B7-ground-normal-from-first-read-copy'
file = 'rts\Lua\LuaSyncedRead.cpp'
target = 'headless'
expectedExit = 1
expectedKinds = @('dg', 'dgu')   # MEASURED 30 Sep 2026, runs-v3/20260930-153946-quick: '#B S 360' .. dg=176 (both games), uhmend dgu=4 (at the paused END read the synced handle answers its f=0 copy while the unsynced handle's first read is that END read itself: 'dgu values 3 unequal 1' in both games)
cluster = 'B7 / C2-DIRECT: a direct getter (GetGroundNormal) answered from a copy taken at the first read'
collector = 'the synced ''dg'' column (S blocks) and the unsynced ''dgu'' line from the first checkpoint after the terraform'
find = @('int LuaSyncedRead::GetGroundNormal(lua_State* L)
{
	const float x = luaL_checkfloat(L, 1);
	const float z = luaL_checkfloat(L, 2);

	// raw or smoothed center normal
	const float3& normal = luaL_optboolean(L, 3, false)?
		CGround::GetNormal(x, z, CLuaHandle::GetHandleSynced(L)):
		CGround::GetSmoothNormal(x, z, CLuaHandle::GetHandleSynced(L));

	lua_pushnumber(L, normal.x);
	lua_pushnumber(L, normal.y);
	lua_pushnumber(L, normal.z);
	// slope derives from face normals, include it here
	lua_pushnumber(L, CGround::GetSlope(x, z, CLuaHandle::GetHandleSynced(L)));
	return 4;
}
')
repl = @('#include <map>
#include <tuple>
#include <array>
#include "Sim/Misc/GlobalSynced.h"
int LuaSyncedRead::GetGroundNormal(lua_State* L)
{
	const float x = luaL_checkfloat(L, 1);
	const float z = luaL_checkfloat(L, 2);
	const bool raw = luaL_optboolean(L, 3, false);
	const bool synced = CLuaHandle::GetHandleSynced(L);
	// ONE FAULT (B7 / C2-DIRECT, GetGroundNormal, 30 Sep 2026): the normal and slope answered from a copy taken at the first
	// read of the point, per synced / unsynced handle
	static std::map<std::tuple<float, float, bool, bool>, std::array<float, 4>> chkCopy;
	const auto key = std::make_tuple(x, z, raw, synced);
	auto it = chkCopy.find(key);
	if (it == chkCopy.end()) {
		const float3& normal = raw? CGround::GetNormal(x, z, synced): CGround::GetSmoothNormal(x, z, synced);
		it = chkCopy.emplace(key, std::array<float, 4>{ normal.x, normal.y, normal.z, CGround::GetSlope(x, z, synced) }).first;
	}
	lua_pushnumber(L, it->second[0]);
	lua_pushnumber(L, it->second[1]);
	lua_pushnumber(L, it->second[2]);
	lua_pushnumber(L, it->second[3]);
	return 4;
}
')
}
