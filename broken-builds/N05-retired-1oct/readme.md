# N05: the five pairs retired on 1 Oct 2026 (the operator's ruling 36)

The b-api, b-drag, c-append, c-append-window and c-append-window-v2 pairs (fault + control) re-gated on 30 Sep - 1 Oct
2026 onto the churn's group ids. Never qualified: every fault ran exit 0 with every block identical in the quick check
(runs-v3/20261001-0154xx..0207xx-quick). The operator's finding: b-drag is the same code as b-api with another group
number, c-append-window is the same as c-append-window-v2; the c faults act only when a unit is shift-added to a
selection of exactly one other unit (the churn shift-adds a unit that is already selected, so they never fire); the b
faults never brought a dead unit into the selection the n05 record reads.

Replaced by one build per path, from the bug itself (a unit that dies while selected or in a control group must not come
back through a Lua select, a drag-select or a shift-add):

- `N05-lua-select-answers-retired-id` (Spring.SelectUnit, LuaUnsyncedCtrl.cpp:1515)
- `N05-shift-add-answers-retired-id` (the append form of Spring.SelectUnitArray, TableSelectionCommonFunc)
- `N05-drag-select-answers-retired-id` (CSelectedUnitsHandler::HandleUnitBoxSelection given its own per-team candidate
  list, fed at creation and never trimmed at deletion; the operator's ruling 38 - a broken build is a changed engine:
  built on the gui leg's box scene, where two of the six solars die at 1000)

This folder has no exe or fault-patch.ps1 at its top, so tools\sweep skips it (as it skips N05-originals). The
artifacts stay as the memory rule asks.

## The a-draw pair (retired 1 Oct 2026, evening - the operator's ruling 38)

`N05-shared-a-draw-fault` / `-control` (rts/Game/UI/Groups/Group.cpp: a dead unit's id kept in its group 90 frames
longer, group 1 of team 0's handler) is the same code as `N05-shared-a-hotkey-fault` with another group number - both
crash in CSelectedUnitsHandler::Draw after the group select (the a-draw proof: runs-v3/20261001-004638-quick, h1
FAIL-EXIT(-1003) at frame 280). One path, one build: the a-hotkey pair stays as the group path's build.
