# Review row 79 (30 Sep 2026): the death order - gui4's 'rt death order' (callin-first / same-draw / draw-first) until then.
# The base delivers UnitDestroyed to every Lua handle inside the kill (CUnit::KillUnit, Unit.cpp:486) and keeps drawing the
# dead unit until its deletion one frame or more later (CUnitHandler::DeleteUnit: RenderUnitDestroyed, then the drawer's
# row goes): the callin comes first, the picture loses the unit after. THIS BUILD retires the drawing at the kill (noDraw)
# and delivers the UNSYNCED handles' UnitDestroyed only at the deletion, right before RenderUnitDestroyed - the unit
# vanishes from the picture a frame before the game's death handlers run (draw-first). The checker's scene: the 9q hold's
# third single step kills the 9r unit reclaimed on gui2; the 'n04kill' capture right after it shows the dead unit at A on
# the base ('view n04kill at A,C') and C alone here; the widget's 'UnitDestroyed' line of that unit moves from the kill
# step's frame to the deletion's, beside 'n04 RenderUnitDestroyed' (every leg's EV stream moves the same way for every
# unit death).
@{
name = 'unit-drawing-retired-before-its-destroyed-callin'
target = 'spring'
expectedExit = 1
expectedKinds = @('view', 'UnitDestroyed')   # MEASURED 30 Sep 2026, runs-v3/20260930-175346-check: gui2 'view n04kill at C' against the base's 'A,C' (cap view=2) and its EV UnitDestroyed lines moved to the deletion's frame (UnitDestroyed=640); gui's EV stream moved the same way for every death
cluster = 'The death order: the drawing retired at the kill, the destroyed callin only at the deletion'
collector = "gui2's 'view n04kill at <labels>' (base A,C) and the 'UnitDestroyed' / 'n04 RenderUnitDestroyed' order of its EV stream"
changes = @(
  @{ file = 'rts\Sim\Units\Unit.cpp';
     find = @('	// pre-destruction event; unit may be kept around for its death sequence
	eventHandler.UnitDestroyed(this, attacker, weaponDefID);
');
     repl = @('	// ONE FAULT (review row 79, 30 Sep 2026): the drawing retired at the kill, before the destroyed callin
	noDraw = true;
	// pre-destruction event; unit may be kept around for its death sequence
	eventHandler.UnitDestroyed(this, attacker, weaponDefID);
') },
  @{ file = 'rts\Lua\LuaHandle.cpp';
     find = @('void CLuaHandle::UnitDestroyed(const CUnit* unit, const CUnit* attacker, int weaponDefID)
{
',
'void CLuaHandle::RenderUnitDestroyed(const CUnit* unit)
{
');
     repl = @('#include <unordered_map>
#include <unordered_set>
// ONE FAULT (review row 79, 30 Sep 2026): an unsynced handle gets UnitDestroyed only at the deletion (before its
// RenderUnitDestroyed); the ids held back per handle
static std::unordered_map<const CLuaHandle*, std::unordered_set<int>> chkHeldDestroyed;
static bool chkDeliveringHeld = false;
void CLuaHandle::UnitDestroyed(const CUnit* unit, const CUnit* attacker, int weaponDefID)
{
	if (!GetHandleSynced(L) && !chkDeliveringHeld) {
		chkHeldDestroyed[this].insert(unit->id);
		return;
	}
',
'void CLuaHandle::RenderUnitDestroyed(const CUnit* unit)
{
	if (!GetHandleSynced(L)) {
		auto& held = chkHeldDestroyed[this];
		if (held.erase(unit->id) > 0) {
			chkDeliveringHeld = true;
			UnitDestroyed(unit, nullptr, -1);
			chkDeliveringHeld = false;
		}
	}
') }
)
}
