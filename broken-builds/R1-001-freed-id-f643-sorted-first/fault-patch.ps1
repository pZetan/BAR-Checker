    @{ name    = 'R1-001-freed-id-f643-sorted-first'
       cluster = 'R1-001 Dead selected unit dereferenced by selection readers - manifestation 2 isolated to the f=643 kill-selected-immediate cluster (chk3_oracle_ui.lua SELK, no lead reader: the storm''s own order puts GetSelectedUnitsSorted first at K+2): only the units RemoveUnit is asked to drop at frame 643 keep their id and lose their death dependence'
       collector = "process exit code + stream completeness; the '#B SELK 643/644' blocks record the dying victims (176,207,299) before the crash"
       file    = 'rts\Game\SelectedUnitsHandler.cpp'
       # Same statement as R1-001-dead-id-kept-in-selection, gated to the one frame in
       # which BAR's unit_dead.lua asks RemoveUnit to drop cluster 1's victims. Meant
       # to isolate PushUnitListSortedByDef (LuaUnsyncedRead.cpp:441) as the first
       # dereference at GameFrame(645); measured, the engine's own cursor reader
       # reaches the freed ids first from CGame::UpdateUnsynced (Game.cpp:1405), which
       # runs between the deletion's sim frame (644) and the next GameFrame on every
       # leg, headless included. The per-reader isolation therefore stops at these two
       # clusters: every further gated variant would measure this same site.
       find    = '	if (selectedUnits.erase(unit->id)) {'
       repl    = "	if (gs->frameNum == 643) { DeleteDeathDependence(unit, DEPENDENCE_SELECTED); return; }`n	if (selectedUnits.erase(unit->id)) {"
       # MEASURED 5 Sep 2026 (control runs-v3/20260905-020811-check vs broken
       # runs-v3/20260905-022709-quick): '#B SELK 642/643/644' = 'selk 176,207,299'
       # (control: 642 same, 643/644 empty), last UI block '#B SELK 644'; h1 access
       # violation at f=644: SelectedUnitsHandler.cpp:885 CSelectedUnitsHandler::GetDefaultCmd
       # (the leader dereference) <- GuiHandler.cpp:1715 GetDefaultCommand <-
       # GuiHandler.cpp:1133 SetCursorIcon <- GuiHandler.cpp:1051 Update <- Game.cpp:1405
       # UpdateUnsynced <- Game.cpp:1436 Draw; measure.py UI-FILE SELK=41 L=210 EV=210,
       # SYNCED-FILE S=210 U=210; wrapper 'QUICK RESULT: FAIL-EXIT(-1003)', exit 1.
       # No expectedKinds: a FAIL-EXIT verdict carries no 'kinds:' part.
       sigName = 'cluster-1 victims freed while selected: dying ids recorded at SELK 643/644, then process death at f=644 in GetDefaultCmd' },
