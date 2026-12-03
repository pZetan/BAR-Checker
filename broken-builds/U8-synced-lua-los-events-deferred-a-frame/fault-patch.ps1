# Unit 8 idea 2 (the operator's ruling 46, 1 Oct 2026; untrusted_old_notes\ideaforunit8.txt item 2): a sim path that depends
# on who receives LOS events. The engine raises UnitEnteredLos / UnitLeftLos from the unit's LOS update (Unit.cpp:882) to
# every client that can read the allyteam - the synced LuaRules handle among them only while a synced gadget defines the
# callin (BAR's never do; the checker's oracle does for the last 20 frames of the first game, chk3_oracle.lua
# 'los-listen'). THIS BUILD takes the path a parallel LOS update would take with its synced Lua deliveries moved to the
# commit point: a synced Lua handle's LOS callins are queued (the unit's id, team, allyteam and def captured) and run at
# the handle's next GameFrame, before its Lua GameFrame; every other client (the unsynced handles, the AIs) receives them
# at once as before. The checker's listener stamps each delivery with the frame it runs in and counts those of its source scene's
# units only (the B17/B20 floor scene's teeth, transports and cargo), so that scene's hundreds of deliveries of 4797-4798
# read 4798-4799 under this build ('losev' lines of the S block of 4800, the leg agreement and
# every leg's baseline). The deferral exists only while such a listener exists: nothing moves outside the window.
@{
name = 'U8-synced-lua-los-events-deferred-a-frame'
file = 'rts\Lua\LuaHandle.cpp'
target = 'headless'
expectedExit = 1
expectedKinds = @('losev')   # MEASURED 1 Oct 2026: (filled from the proof run)
cluster = 'Unit 8 idea 2: the synced Lua handle''s LOS events delivered at the next frame'
collector = "the S block's 'losev <frame> <in|out> <allyteam> <n>' lines at 4800 (chk3_oracle.lua, the synced listener of 4780)"
requiredLeg = 'h1'
find = @('void CLuaHandle::LosCallIn(const LuaHashString& hs,
                           const CUnit* unit, int allyTeam)
{
	RECOIL_DETAILED_TRACY_ZONE;
	LUA_CALL_IN_CHECK(L);
	luaL_checkstack(L, 6, __func__);
	if (!hs.GetGlobalFunc(L))
		return;

	lua_pushnumber(L, unit->id);
	lua_pushnumber(L, unit->team);
	if (GetHandleFullRead(L)) {
		lua_pushnumber(L, allyTeam);
		lua_pushnumber(L, unit->unitDef->id);
	}

	// call the routine
	RunCallIn(L, hs, GetHandleFullRead(L) ? 4 : 2, 0);
}
', 'void CLuaHandle::GameFrame(int frameNum)
{
	RECOIL_DETAILED_TRACY_ZONE;
	if (killMe) {
		const std::string msg = GetName() + ((!killMsg.empty())? ": " + killMsg: "");

		LOG("[%s] disabled %s", __func__, msg.c_str());
		delete this;
		return;
	}
')
repl = @('// (the fault, Unit 8 idea 2: see the queue declared before CLuaHandle::GameFrame)
void CLuaHandle::LosCallIn(const LuaHashString& hs,
                           const CUnit* unit, int allyTeam)
{
	RECOIL_DETAILED_TRACY_ZONE;
	LUA_CALL_IN_CHECK(L);
	luaL_checkstack(L, 6, __func__);
	if (!hs.GetGlobalFunc(L))
		return;

	if (GetHandleSynced(L)) {
		lua_pop(L, 1);
		chkDeferredLos[this].push_back({&hs, unit->id, unit->team, allyTeam, unit->unitDef->id});
		return;
	}

	lua_pushnumber(L, unit->id);
	lua_pushnumber(L, unit->team);
	if (GetHandleFullRead(L)) {
		lua_pushnumber(L, allyTeam);
		lua_pushnumber(L, unit->unitDef->id);
	}

	// call the routine
	RunCallIn(L, hs, GetHandleFullRead(L) ? 4 : 2, 0);
}
', '// ONE FAULT (Unit 8 idea 2, the operator''s ruling 46, 1 Oct 2026): a synced Lua handle''s LOS callins are queued and
// run at the handle''s next GameFrame (the commit point of a parallel LOS update), with the unit''s id, team, allyteam and
// def captured; every other client receives them at once. (Declared here: GameFrame comes first in the file - 2 Oct 2026,
// the first build failed with C2065, chkDeferredLos undeclared, at LuaHandle.cpp:864.)
#include <map>
#include <vector>
struct ChkDeferredLos { const LuaHashString* hs; int unitID; int team; int allyTeam; int defID; };
static std::map<const CLuaHandle*, std::vector<ChkDeferredLos>> chkDeferredLos;

void CLuaHandle::GameFrame(int frameNum)
{
	RECOIL_DETAILED_TRACY_ZONE;
	if (killMe) {
		const std::string msg = GetName() + ((!killMsg.empty())? ": " + killMsg: "");

		LOG("[%s] disabled %s", __func__, msg.c_str());
		delete this;
		chkDeferredLos.erase(this);
		return;
	}

	// (the fault: the LOS callins queued by LosCallIn since the last frame, run now - before this frame''s Lua GameFrame)
	{
		auto it = chkDeferredLos.find(this);
		if (it != chkDeferredLos.end() && !it->second.empty()) {
			std::vector<ChkDeferredLos> queued;
			queued.swap(it->second);
			LUA_CALL_IN_CHECK(L);
			for (const ChkDeferredLos& d: queued) {
				luaL_checkstack(L, 6, __func__);
				if (!d.hs->GetGlobalFunc(L))
					continue;
				lua_pushnumber(L, d.unitID);
				lua_pushnumber(L, d.team);
				if (GetHandleFullRead(L)) {
					lua_pushnumber(L, d.allyTeam);
					lua_pushnumber(L, d.defID);
				}
				RunCallIn(L, *d.hs, GetHandleFullRead(L) ? 4 : 2, 0);
			}
		}
	}
')
}
