# B7 / C2-DIRECT, GetTeamMaxUnits' second return (review row 43, 30 Sep 2026): past frame 600 the team's current unit count
# is answered from a copy taken at the first read of that team; team 1's count in the 'dg' column stops following its
# losses and births.
@{
name = 'B7-team-unit-count-from-first-read-copy'
file = 'rts\Lua\LuaSyncedRead.cpp'
target = 'both'   # 30 Sep 2026: gui2's held-frame reads (review row 50) carry it too - the rendered exe as well
expectedExit = 1
expectedKinds = @('dg')   # MEASURED 30 Sep 2026 (quick, h1): runs-v3/20260930-110625-quick FAIL, kinds chk_results[dg=284] alone
cluster = 'B7 / C2-DIRECT: a direct getter (GetTeamMaxUnits'' current count) answered from a copy taken at the first read'
collector = 'the ''dg'' column line (team 1''s current unit count) from the checkpoints after frame 600'
find = @('int LuaSyncedRead::GetTeamMaxUnits(lua_State* L)
{
	const auto team = ParseTeam(L, __func__, 1);
	if (team == nullptr)
		return 0;

	lua_pushnumber(L, team->GetMaxUnits());

	if (LuaUtils::IsAlliedTeam(L, team->teamNum))
		lua_pushnumber(L, team->GetNumUnits());
	else
		lua_pushnil(L);

	return 2;
}
')
repl = @('#include <map>
#include <tuple>
#include <array>
#include "Sim/Misc/GlobalSynced.h"
int LuaSyncedRead::GetTeamMaxUnits(lua_State* L)
{
	const auto team = ParseTeam(L, __func__, 1);
	if (team == nullptr)
		return 0;

	lua_pushnumber(L, team->GetMaxUnits());

	// ONE FAULT (B7 / C2-DIRECT, GetTeamMaxUnits, 30 Sep 2026): past frame 600 the team''s current unit count is answered from a
	// copy taken at the first read of that team
	static std::map<int, int> chkCopy;
	if (LuaUtils::IsAlliedTeam(L, team->teamNum) && gs->frameNum > 600) {
		auto it = chkCopy.find(team->teamNum);
		if (it == chkCopy.end())
			it = chkCopy.emplace(team->teamNum, team->GetNumUnits()).first;
		lua_pushnumber(L, it->second);
	} else if (LuaUtils::IsAlliedTeam(L, team->teamNum))
		lua_pushnumber(L, team->GetNumUnits());
	else
		lua_pushnil(L);

	return 2;
}
')
}
