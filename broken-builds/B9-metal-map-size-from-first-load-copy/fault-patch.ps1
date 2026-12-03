# B9 / C2-UNWRAPPED, GetMetalMapSize (review row 52, 30 Sep 2026): the metal map's size answered from a copy taken at the
# process's first read and kept across the in-process reload: the second game (another map, 1024 x 768 metal squares)
# reads the first map's 768 x 768 in its 'mm' columns.
@{
name = 'B9-metal-map-size-from-first-load-copy'
file = 'rts\Lua\LuaMetalMap.cpp'
target = 'headless'
expectedExit = 1
expectedKinds = @('mm')   # MEASURED 30 Sep 2026 (quick, h1): runs-v3/20260930-111603-quick FAIL, kinds chk_results[mm=52] alone
cluster = 'B9 / C2-UNWRAPPED: a metal-map getter (GetMetalMapSize) answered from a copy taken at the first load'
collector = 'the ''mm'' column line of the second game''s checkpoints'
find = @('int LuaMetalMap::GetMetalMapSize(lua_State* L)
{
	RECOIL_DETAILED_TRACY_ZONE;
	lua_pushnumber(L, metalMap.GetSizeX());
	lua_pushnumber(L, metalMap.GetSizeZ());
	return 2;
}
')
repl = @('#include <array>
int LuaMetalMap::GetMetalMapSize(lua_State* L)
{
	RECOIL_DETAILED_TRACY_ZONE;
	// ONE FAULT (B9 / C2-UNWRAPPED, GetMetalMapSize, 30 Sep 2026): the size answered from a copy taken at the process''s first
	// read, kept across the in-process reload (the second game''s map is 1024 x 768 metal squares, the first 768 x 768)
	static const std::array<int, 2> chkCopy = { metalMap.GetSizeX(), metalMap.GetSizeZ() };
	lua_pushnumber(L, chkCopy[0]);
	lua_pushnumber(L, chkCopy[1]);
	return 2;
}
')
}
