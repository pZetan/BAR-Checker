# B9 / C2-UNWRAPPED (24 Sep 2026): past frame 600 Spring.GetMetalAmount answers each square from a copy taken at
# the first read of that square, so the synced write at f=4535 ('metal-write', SetMetalAmount(25, 100, 7.5)) never
# reaches a reader that saw the square before: the 'mm' columns keep the old amount from 4560 on.
@{
name = 'B9-metal-amount-from-first-read-copy'
file = 'rts\Lua\LuaMetalMap.cpp'
target = 'headless'
expectedExit = 1
expectedKinds = @('mm')   # record kinds this build must move, copied from the FAIL line's kinds: part
# MEASURED 24 Sep 2026: -Mode quick, runs-v3/20260924-2258xx-quick against the b7fix pin: "QUICK (incomplete): FAIL - block 'chk_results|#B S 4560' differs [10 differ, 0 missing, 0 extra of 780] kinds: chk_results[mm=20]", exit 1, 85 s: the amount at (25, 100) keeps its pre-write value from 4560
cluster = 'B9 / C2-UNWRAPPED: a metal-map getter (GetMetalAmount) answered from a copy taken at the first read of that square'
collector = 'the ''mm'' column line of every checkpoint from 4560 (synced S and unsynced U blocks): the amount at metal square (25, 100) keeps its pre-write value after ''metal-write'' (f=4535)'
find = @('int LuaMetalMap::GetMetalAmount(lua_State* L)
{
	RECOIL_DETAILED_TRACY_ZONE;
	const int x = luaL_checkint(L, 1);
	const int z = luaL_checkint(L, 2);
	// GetMetalAmount automatically clamps the value
	lua_pushnumber(L, metalMap.GetMetalAmount(x, z));
	return 1;
}
')
repl = @('#include <map>
#include "Sim/Misc/GlobalSynced.h"
int LuaMetalMap::GetMetalAmount(lua_State* L)
{
	RECOIL_DETAILED_TRACY_ZONE;
	const int x = luaL_checkint(L, 1);
	const int z = luaL_checkint(L, 2);
	// ONE FAULT (B9 / C2-UNWRAPPED, 24 Sep 2026): past frame 600 the answer is a copy taken at the square''s first read
	if (gs->frameNum > 600) {
		static std::map<std::pair<int, int>, float> chkCopy;
		auto it = chkCopy.find(std::make_pair(x, z));
		if (it == chkCopy.end())
			it = chkCopy.emplace(std::make_pair(x, z), metalMap.GetMetalAmount(x, z)).first;
		lua_pushnumber(L, it->second);
		return 1;
	}
	// GetMetalAmount automatically clamps the value
	lua_pushnumber(L, metalMap.GetMetalAmount(x, z));
	return 1;
}
')
}
