# B9 / C2-UNWRAPPED, GetMetalExtraction (review row 54, 30 Sep 2026): past frame 600 the extraction at a metal square is
# answered from a copy taken at the square's first read, so the late Gaia extractor on square (25, 100) (4797, since
# 30 Sep 2026) never reaches a reader that saw the square before: the 'mm' column keeps 0 at the S 4800 checkpoint.
@{
name = 'B9-metal-extraction-from-first-read-copy'
file = 'rts\Lua\LuaMetalMap.cpp'
target = 'headless'
expectedExit = 1
expectedKinds = @('mm')   # MEASURED 30 Sep 2026, runs-v3/20260930-164755-quick: '#B S 4800' and '#B U 4800' mm=4 (the extraction read 0 instead of 2 at the checker's Gaia extractor); no other kind
cluster = 'B9 / C2-UNWRAPPED: a metal-map getter (GetMetalExtraction) answered from a copy taken at the first read'
collector = 'the ''mm'' column line of the S 4800 checkpoint (synced S and unsynced U blocks)'
find = @('int LuaMetalMap::GetMetalExtraction(lua_State* L)
{
	RECOIL_DETAILED_TRACY_ZONE;
	const int x = luaL_checkint(L, 1);
	const int z = luaL_checkint(L, 2);
	// GetMetalExtraction automatically clamps the value
	lua_pushnumber(L, metalMap.GetMetalExtraction(x, z));
	return 1;
}
')
repl = @('#include <map>
#include "Sim/Misc/GlobalSynced.h"
int LuaMetalMap::GetMetalExtraction(lua_State* L)
{
	RECOIL_DETAILED_TRACY_ZONE;
	const int x = luaL_checkint(L, 1);
	const int z = luaL_checkint(L, 2);
	// ONE FAULT (B9 / C2-UNWRAPPED, GetMetalExtraction, 30 Sep 2026): past frame 600 the answer is a copy taken at the square''s
	// first read
	if (gs->frameNum > 600) {
		static std::map<std::pair<int, int>, float> chkCopy;
		auto it = chkCopy.find(std::make_pair(x, z));
		if (it == chkCopy.end())
			it = chkCopy.emplace(std::make_pair(x, z), metalMap.GetMetalExtraction(x, z)).first;
		lua_pushnumber(L, it->second);
		return 1;
	}
	// GetMetalExtraction automatically clamps the value
	lua_pushnumber(L, metalMap.GetMetalExtraction(x, z));
	return 1;
}
')
}
