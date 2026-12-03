# FAILED ATTEMPT - not a retained build (5 Sep 2026)

Case `R1-001-freed-id-f643-sorted-first`, idea R1-001 (dead selected unit
dereferenced by selection readers). No executable is kept here; `fault-patch.ps1`
and `SelectedUnitsHandler.cpp.orig` stay as the record of what was patched.

## What was patched

`rts\Game\SelectedUnitsHandler.cpp`, CSelectedUnitsHandler::RemoveUnit, one line
inserted before `	if (selectedUnits.erase(unit->id)) {`:

    	if (gs->frameNum == 643) { DeleteDeathDependence(unit, DEPENDENCE_SELECTED); return; }

i.e. the removal at death is lost and the death dependence dropped, but only for
units RemoveUnit is asked to drop in frame 643 - at that time the checker content
killed three selected team-0 units at frame 643 (a "kill-selected-immediate
cluster") and put a LuaUI reader first at frame 645, meant to isolate
GetSelectedUnitsSorted as the reader that dereferences the freed ids.

## What it measured

Run `runs-v3/20260905-022709-quick` against control
`runs-v3/20260905-020811-check` (the content of that time, since removed): wrapper
`QUICK RESULT: FAIL-EXIT(-1003)`, exit 1. h1 access violation at f=644 in
`SelectedUnitsHandler.cpp:885 CSelectedUnitsHandler::GetDefaultCmd` (leader
dereference) <- `GuiHandler.cpp:1715 GetDefaultCommand` <- `GuiHandler.cpp:1133
SetCursorIcon` <- `GuiHandler.cpp:1051 Update` <- `Game.cpp:1405 UpdateUnsynced`
<- `Game.cpp:1436 Draw`. The then-recorded `#B SELK 643/644` blocks carried the
dying ids 176,207,299 where control was empty.

## Why it is not retained

It proves no distinct manifestation. The crash site and the verdict are the same
as `R1-001-dead-id-kept-in-selection` (the general form of the same statement) and
as `R1-001-freed-id-f703-counts-first`: the engine's own cursor reader runs from
CGame::UpdateUnsynced between sim frames on every leg, headless included, and
reaches a freed id before any LuaUI reader can, so the per-reader isolation the
frame gate was built for cannot work. The kill clusters and the `#B SELK` block it
depended on were removed the same day (idea-specific recording, disruptive scripted
content); the build was not re-run against the final content.
