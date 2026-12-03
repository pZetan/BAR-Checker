# B15 / N04 (25 Sep 2026): "Stock CUS renderer re-adds a destroyed object from pending old-view flags ... one early Rules
# destroy notification while an old valid row and draw flag change coexist; real retirement and replacement follow;
# actual image". The base tells Lua that a unit's rendering is gone at the unit's DELETION (CUnitHandler::DeleteUnit,
# UnitHandler.cpp:292 RenderUnitDestroyed 'while the unit is still valid'), one frame or more after the kill, and BAR's
# cus_gl4.lua drops its draw row on that callin (cus_gl4.lua:2196; its UnitDestroyed handler is empty on purpose,
# :2192-2194). THIS BUILD delivers RenderUnitDestroyed to every UNSYNCED Lua handle at the KILL instead - right after the
# handle's UnitDestroyed callin - and stays silent for that id at the deletion. The dead unit is still in the drawer
# until the deletion and the drawer keeps updating its draw flags (UnitDrawerData.cpp:381, no isDead test), so a flag
# change in between (the checker's camera nudge on gui2 between the 9q hold's third and fourth single steps) makes
# cus_gl4.lua re-add the row from GetRenderUnitsDrawFlagChanged, and nothing drops it at the deletion: the 'n04'
# capture shows an image at A beside the reference at C ('view n04 at A,C' or with an 'X') where the base shows 'C'.
@{
name = 'B15-render-destroyed-notified-at-the-kill'
file = 'rts\Lua\LuaHandle.cpp'
target = 'spring'
expectedExit = 1
expectedKinds = @('n04')   # MEASURED (the sweep of 27 Sep 2026, check mode against pin b3f): gui2 '#B EV 360' differs, kinds n04=2 - the widget's 'n04 render-destroyed-lags' line (chk3_oracle_ui.lua, widget:RenderUnitDestroyed, 25 Sep 2026) is the record; the 'view' placeholder above named the capture the record moved out of
cluster = 'B15 / N04: the render-destroyed notification to Lua at the kill, silent at the deletion; the stock renderer keeps a re-added row'
collector = "the gui2 leg's 'n04' capture after the 9q hold's fourth single step (the 9r measure: labels A / C / X)"
find = @('void CLuaHandle::UnitDestroyed(const CUnit* unit, const CUnit* attacker, int weaponDefID)
{
',
'	lua_pushnumber(L, weaponDefID);

	// call the routine
	RunCallInTraceback(L, cmdStr, argCount, 0, traceBack.GetErrFuncIdx(), false);
}


/*** Called when a unit is transferred between teams.',
'void CLuaHandle::RenderUnitDestroyed(const CUnit* unit)
{
	RECOIL_DETAILED_TRACY_ZONE;
	LUA_CALL_IN_CHECK(L);
')
repl = @('#include <unordered_map>
#include <unordered_set>
// ONE FAULT (B15 / N04, 25 Sep 2026): per handle, the ids whose render-destroyed notification was delivered at the kill
static std::unordered_map<const CLuaHandle*, std::unordered_set<int>> n04EarlyIds;
static bool n04Early = false;
void CLuaHandle::UnitDestroyed(const CUnit* unit, const CUnit* attacker, int weaponDefID)
{
',
'	lua_pushnumber(L, weaponDefID);

	// call the routine
	RunCallInTraceback(L, cmdStr, argCount, 0, traceBack.GetErrFuncIdx(), false);

	// ONE FAULT (B15 / N04, 25 Sep 2026): the render-destroyed notification delivered HERE, at the kill, to the unsynced
	// handles (the row bookkeeping of BAR''s cus_gl4.lua hears it early), and not at the deletion (RenderUnitDestroyed)
	if (!GetHandleSynced(L)) {
		n04EarlyIds[this].insert(unit->id);
		n04Early = true;
		RenderUnitDestroyed(unit);
		n04Early = false;
	}
}


/*** Called when a unit is transferred between teams.',
'void CLuaHandle::RenderUnitDestroyed(const CUnit* unit)
{
	RECOIL_DETAILED_TRACY_ZONE;
	// ONE FAULT (B15 / N04, 25 Sep 2026): told at the kill (UnitDestroyed above), silent at the deletion
	if (!n04Early && n04EarlyIds[this].erase(unit->id) > 0)
		return;
	LUA_CALL_IN_CHECK(L);
')
}
