# FAILED ATTEMPT - not a retained build (5 Sep 2026)

Case `R1-001-death-dependence-only`, idea R1-001 (dead selected unit dereferenced
by selection readers). No executable is kept here; `SelectedUnitsHandler.cpp.orig`
stays as the record. Built on purpose to settle, with evidence, whether the
engine's own selection scrub at deletion is ever load-bearing under stock BAR
content.

## What was patched

`rts\Game\SelectedUnitsHandler.cpp`, CSelectedUnitsHandler::DependentDied
(:728), the one line that erases a deleted unit's id from the selection:

    	selectedUnits.erase(static_cast<CUnit*>(o)->id);

replaced by

    	if (gs->frameNum <= 600) selectedUnits.erase(static_cast<CUnit*>(o)->id);

so past frame 600 the engine never removes a freed unit's id from the selection at
deletion. Nothing else changed: the removal at the UnitDestroyed event (BAR's
luarules/gadgets/unit_dead.lua:18 -> Spring.SetUnitNoSelect ->
LuaUnsyncedCtrl.cpp:2313 -> CSelectedUnitsHandler::RemoveUnit) stays intact.

## What it measured

Run `runs-v3/20260905-065859-quick` against control
`runs-v3/20260905-064412-check`, the final R1-001 content: wrapper
`QUICK (incomplete): pass-so-far - 1654 blocks identical`, exit 0; measure.py
`SYNCED-FILE: all blocks identical`, `UI-FILE: all blocks identical`; the engine
exited 0 with both dumps. Nothing moved.

## What that means

The inference from the probe measurement (run 20260905-015936-quick: a selected
unit is already out of the selection when the first unsynced UnitDestroyed
handler runs) is now confirmed by a build: with stock content a unit that dies
while selected is removed inside the kill, so by the time its object is freed
there is nothing left for DependentDied to erase. A candidate that breaks only
the engine-side scrub is therefore invisible to this checker AND to the game; the
class is detected only when the removal at death is lost as well
(`R1-001-dead-id-kept-in-selection`, which drops both in one RemoveUnit
statement, and `R1-001-dying-unit-kept-selected`, which drops the removal alone).
That is a documented blind spot, not a distinct manifestation, so the build is
not retained.
