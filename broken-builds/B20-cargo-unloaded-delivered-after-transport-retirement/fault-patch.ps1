# B20 / N10 (26 Sep 2026): "Stock transport Info panel repeats a getter across real retirement ... Fault advances one
# normally pending retirement between reads". The base tells the unsynced Lua handles UnitUnloaded in the frame of the
# release (Unit.cpp:826 / :2756), before the transport''s own deletion. THIS BUILD holds every UnitUnloaded callin of an
# unsynced handle until its next GameFrame (the B13 pattern, LuaHandle.cpp) past frame 300 and delivers it with the ids it
# carried: when the transport was removed in that frame (the checker''s scene, chk3_oracle.lua ''transport-remove'': four
# transports removed reclaimed per frame from 319 to 358 on gui2, each cargo released and dead in the same frame), the stock
# Info panel and the unit callin records hear of the unload one frame after the transport''s retirement.
@{
name = 'B20-cargo-unloaded-delivered-after-transport-retirement'
file = 'rts\Lua\LuaHandle.cpp'
target = 'spring'
expectedExit = 1
expectedKinds = @('UnitUnloaded')   # MEASURED 26 Sep 2026 against pin b2: gui EV 360 (the two UnitUnloaded lines a frame later) and gui2 EV 360
cluster = 'B20 / N10: the cargo''s UnitUnloaded callin delivered to the unsynced handles one frame late, after the transport''s retirement'
collector = 'gui2''s UnitUnloaded event lines (EV 360) and row 339''s Console lines (''Removed widget: ...'')'
find = @('void CLuaHandle::GameFrame(int frameNum)
{
',
'	RunDelayedFunctions(frameNum);
',
'void CLuaHandle::UnitUnloaded(const CUnit* unit, const CUnit* transport)
{
	RECOIL_DETAILED_TRACY_ZONE;
	LUA_CALL_IN_CHECK(L);
	luaL_checkstack(L, 8, __func__);
')
repl = @('#include <deque>
#include <array>
#include <unordered_map>
#include "Sim/Misc/GlobalSynced.h"
// ONE FAULT (B20 / N10, 26 Sep 2026): per unsynced handle, the UnitUnloaded callins held (as ids) until its next GameFrame
static std::unordered_map<const CLuaHandle*, std::deque<std::array<int, 5>>> n10HeldUnloads;
static bool n10Delivering = false;
void CLuaHandle::GameFrame(int frameNum)
{
',
'	RunDelayedFunctions(frameNum);

	// ONE FAULT (B20 / N10, 26 Sep 2026): the unloads held since the previous frame delivered now, one frame late, by id
	{
		auto held = n10HeldUnloads.find(this);
		if (held != n10HeldUnloads.end() && !held->second.empty()) {
			auto q = std::move(held->second);
			held->second.clear();
			n10Delivering = true;
			for (const auto& v : q) {
				LUA_CALL_IN_CHECK(L);
				luaL_checkstack(L, 8, __func__);
				const LuaUtils::ScopedDebugTraceBack traceBack(L);
				static const LuaHashString n10CmdStr("UnitUnloaded");
				if (!n10CmdStr.GetGlobalFunc(L))
					continue;
				lua_pushnumber(L, v[0]);
				lua_pushnumber(L, v[1]);
				lua_pushnumber(L, v[2]);
				lua_pushnumber(L, v[3]);
				lua_pushnumber(L, v[4]);
				RunCallInTraceback(L, n10CmdStr, 5, 0, traceBack.GetErrFuncIdx(), false);
			}
			n10Delivering = false;
		}
	}
',
'void CLuaHandle::UnitUnloaded(const CUnit* unit, const CUnit* transport)
{
	RECOIL_DETAILED_TRACY_ZONE;
	// ONE FAULT (B20 / N10): an unsynced handle hears this at its next GameFrame, not now (past frame 300)
	if (!n10Delivering && !GetHandleSynced(L) && gs->frameNum >= 300) {
		n10HeldUnloads[this].push_back({ unit->id, unit->unitDef->id, unit->team, transport->id, transport->team });
		return;
	}
	LUA_CALL_IN_CHECK(L);
	luaL_checkstack(L, 8, __func__);
')
}
