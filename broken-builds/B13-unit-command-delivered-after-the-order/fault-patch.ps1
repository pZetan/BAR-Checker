# B13 / N02 (25 Sep 2026): "Stock factory grid queue/quota decisions after delayed UnitCommand and menu refresh ... Saved fault
# extra dequeue and quota1 vs0". The base tells Lua about a command as it is given, before the command is applied
# (CCommandAI::GiveCommand, CommandAI.cpp:821-829: eventHandler.UnitCommand, then GiveCommandReal), and BAR's grid menu
# relies on that moment: its widget:UnitCommand PREDICTS the factory's queue change from the command's options because "the
# command queue of the factory hasn't updated yet" (gui_gridmenu.lua:2941-2970, its own comment :1755-1763) and resyncs its
# counts from the cmd descs afterwards. THIS BUILD makes every UNSYNCED Lua handle (LuaUI, the unsynced LuaRules) hear the
# callin one frame late instead - the handover's delayed notification, the synced world untouched. (Third form, 30 Sep 2026:
# the first form delivered a held callin at the handle's NEXT GameFrame, which for an order read from the net at frameNum
# 120 and applied before SimFrame 121 is GameFrame(121) itself - before that frame's Lua GameFrame callin, with no widget
# Update in between, so the grid menu's prediction still preceded every refresh; now a callin held at frame H is delivered
# at the first GameFrame numbered H + 2 or more - at least one full frame with its Updates between order and notification.)
# The stock widget's prediction then lands on a count already resynced (the displayed queue doubles after the batch), and
# each right click's prediction lands a frame after the engine's own change, so the display runs ahead of the queue: the
# quota path is reached with a build still queued. (A second form held the callin until the next order was given anywhere,
# CommandAI.cpp; measured 25 Sep 2026 against pin plb13 the player leg's record did not move - the next order's own
# resync followed within the same frame - while the other legs' EV streams moved.)
@{
name = 'B13-unit-command-delivered-after-the-order'
file = 'rts\Lua\LuaHandle.cpp'
target = 'spring'
expectedExit = 1
expectedKinds = @('UnitCommand/64', 'menu')   # MEASURED 30 Sep 2026 (third form), runs-v3/20260930-231506-check: gui3 cap 'menu' at plq5 (the doubled count on the refreshed cell) and the gui / gui2 UnitCommand/64 event lines. MEASURED 26 Sep 2026 against pin b11e: the gui / gui2 / rt event streams' UnitCommand lines move (66 / 3 / 10 blocks); the player leg's 'plq' and 'menu green' lines do NOT (the stock grid menu resyncs its counts from the command descriptions on its own) - a finding about the check, on the B13 row
cluster = 'B13 / N02: the UnitCommand callin one frame late for the unsynced Lua handles; the stock grid menu counts it on a refreshed count'
collector = "the player leg's PLPERLEG blocks (plq lines) and its captures' menu measures at the plq / plq5 / plq0 holds"
find = @('void CLuaHandle::GameFrame(int frameNum)
{
',
'void CLuaHandle::UnitCommand(const CUnit* unit, const Command& command, int playerNum, bool fromSynced, bool fromLua)
{
	RECOIL_DETAILED_TRACY_ZONE;
	LUA_CALL_IN_CHECK(L);
	luaL_checkstack(L, 1 + 7 + 3, __func__);
',
'	RunDelayedFunctions(frameNum);
')
repl = @('#include <deque>
#include <tuple>
#include <unordered_map>
#include "Sim/Units/UnitHandler.h"
// ONE FAULT (B13 / N02, 25 Sep 2026): per unsynced handle, the UnitCommand callins held until its next GameFrame
// (declared here, before GameFrame, which precedes UnitCommand in this file - the first build failed on that order)
static std::unordered_map<const CLuaHandle*, std::deque<std::tuple<int, int, Command, int, bool, bool>>> n02HeldUnitCommands;   // (held frame, unit, ...)
static bool n02Delivering = false;
void CLuaHandle::GameFrame(int frameNum)
{
',
'void CLuaHandle::UnitCommand(const CUnit* unit, const Command& command, int playerNum, bool fromSynced, bool fromLua)
{
	RECOIL_DETAILED_TRACY_ZONE;
	// ONE FAULT (B13 / N02): an unsynced handle hears this at its next GameFrame, not now
	if (!n02Delivering && !GetHandleSynced(L)) {
		n02HeldUnitCommands[this].emplace_back(gs->frameNum, unit->id, command, playerNum, fromSynced, fromLua);
		return;
	}
	LUA_CALL_IN_CHECK(L);
	luaL_checkstack(L, 1 + 7 + 3, __func__);
',
'	RunDelayedFunctions(frameNum);

	// ONE FAULT (B13 / N02, 25 Sep 2026; third form 30 Sep 2026): the callins held at frame H delivered at the first GameFrame
	// numbered H + 2 or more - one full frame late; the younger ones stay held
	{
		auto held = n02HeldUnitCommands.find(this);
		if (held != n02HeldUnitCommands.end() && !held->second.empty()) {
			std::deque<std::tuple<int, int, Command, int, bool, bool>> due, keep;
			for (auto& h : held->second) {
				if (std::get<0>(h) + 2 <= frameNum) due.push_back(h); else keep.push_back(h);
			}
			held->second = std::move(keep);
			n02Delivering = true;
			for (auto& h : due) {
				const CUnit* hu = unitHandler.GetUnit(std::get<1>(h));
				if (hu != nullptr)
					UnitCommand(hu, std::get<2>(h), std::get<3>(h), std::get<4>(h), std::get<5>(h));
			}
			n02Delivering = false;
		}
	}
')
}
