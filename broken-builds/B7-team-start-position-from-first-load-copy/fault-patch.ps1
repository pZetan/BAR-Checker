# B7 / C2-DIRECT, GetTeamStartPosition (review row 45, 30 Sep 2026): the start position answered from a copy taken at the
# process's first read of the team and kept across the in-process reload: team 1's second-game start (4800, 1216 since
# 30 Sep 2026) reads as the first game's (4800, 1200) in the second game's 'dg' columns.
@{
name = 'B7-team-start-position-from-first-load-copy'
file = 'rts\Lua\LuaSyncedRead.cpp'
target = 'headless'
expectedExit = 1
expectedKinds = @('dg')   # MEASURED 30 Sep 2026, runs-v3/20260930-155755-quick: '#B S 0 ##2' .. dg=52 over the second game's blocks; the game's start gadget places team 1's commander by the same getter, so pc/u/wpn/ori/mt and one SYNCRESPONSE moved in game 2 as well
cluster = 'B7 / C2-DIRECT: a direct getter (GetTeamStartPosition) answered from a copy taken at the first load'
collector = 'the ''dg'' column line of the second game''s checkpoints'
find = @('int LuaSyncedRead::GetTeamStartPosition(lua_State* L)
{
	const CTeam* team = ParseTeam(L, __func__, 1);

	if (team == nullptr)
		return 0;
	if (!LuaUtils::IsAlliedTeam(L, team->teamNum))
		return 0;

	const float3& pos = team->GetStartPos();

	lua_pushnumber(L, pos.x);
	lua_pushnumber(L, pos.y);
	lua_pushnumber(L, pos.z);
	lua_pushboolean(L, team->HasValidStartPos());
	return 4;
}
')
repl = @('#include <map>
#include <tuple>
#include <array>
#include "Sim/Misc/GlobalSynced.h"
int LuaSyncedRead::GetTeamStartPosition(lua_State* L)
{
	const CTeam* team = ParseTeam(L, __func__, 1);

	if (team == nullptr)
		return 0;
	if (!LuaUtils::IsAlliedTeam(L, team->teamNum))
		return 0;

	// ONE FAULT (B7 / C2-DIRECT, GetTeamStartPosition, 30 Sep 2026): the start position answered from a copy taken at the
	// process''s first read of the team, kept across the in-process reload
	static std::map<int, float3> chkCopy;
	auto chkIt = chkCopy.find(team->teamNum);
	if (chkIt == chkCopy.end())
		chkIt = chkCopy.emplace(team->teamNum, team->GetStartPos()).first;
	const float3& pos = chkIt->second;

	lua_pushnumber(L, pos.x);
	lua_pushnumber(L, pos.y);
	lua_pushnumber(L, pos.z);
	lua_pushboolean(L, team->HasValidStartPos());
	return 4;
}
')
}
