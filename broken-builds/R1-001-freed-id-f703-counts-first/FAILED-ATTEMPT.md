# FAILED ATTEMPT - not a retained build (5 Sep 2026)

Case `R1-001-freed-id-f703-counts-first`, idea R1-001 (dead selected unit
dereferenced by selection readers). No executable is kept here; `fault-patch.ps1`
and `SelectedUnitsHandler.cpp.orig` stay as the record of what was patched.

## What was patched

`rts\Game\SelectedUnitsHandler.cpp`, CSelectedUnitsHandler::RemoveUnit, one line
inserted before `	if (selectedUnits.erase(unit->id)) {`:

    	if (gs->frameNum == 703) { DeleteDeathDependence(unit, DEPENDENCE_SELECTED); return; }

i.e. the removal at death is lost and the death dependence dropped, but only for
units RemoveUnit is asked to drop in frame 703 - at that time the checker content
killed three selected team-0 units at frame 703 and called
Spring.GetSelectedUnitsCounts first at frame 705, meant to isolate
PushSparseUnitTallyByDef (LuaUnsyncedRead.cpp:461) as the reader that dereferences
the freed ids.

## What it measured

Run `runs-v3/20260905-022246-quick` against control
`runs-v3/20260905-020811-check` (the content of that time, since removed): wrapper
`QUICK RESULT: FAIL-EXIT(-1003)`, exit 1. h1 access violation at f=704 in
`SelectedUnitsHandler.cpp:885 CSelectedUnitsHandler::GetDefaultCmd` (leader
dereference) <- `GuiHandler.cpp:1715 GetDefaultCommand` <- `GuiHandler.cpp:1133
SetCursorIcon` <- `GuiHandler.cpp:1051 Update` <- `Game.cpp:1405 UpdateUnsynced`
<- `Game.cpp:1436 Draw`. The then-recorded `#B SELK 703/704` blocks carried the
dying ids 526,643,896 where control was empty.

## Why it is not retained

It proves no distinct manifestation. The crash site and the verdict are the same
as `R1-001-dead-id-kept-in-selection` (the general form of the same statement) and
as `R1-001-freed-id-f643-sorted-first`: the engine's own cursor reader runs from
CGame::UpdateUnsynced between sim frames on every leg, headless included, and
reaches a freed id before any LuaUI reader can, so the per-reader isolation the
frame gate was built for cannot work. This was the run that established that; the
f643 variant was built and run afterwards anyway and measured the same site. The
kill clusters and the `#B SELK` block it depended on were removed the same day.
