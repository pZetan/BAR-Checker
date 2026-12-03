    @{ name    = 'R1-001-freed-id-f703-counts-first'
       cluster = 'R1-001 Dead selected unit dereferenced by selection readers - manifestation 2 isolated to the f=703 kill-selected-immediate cluster (chk3_oracle_ui.lua SELK, lead reader GetSelectedUnitsCounts at K+2): only the units RemoveUnit is asked to drop at frame 703 keep their id and lose their death dependence'
       collector = "process exit code + stream completeness; the '#B SELK 703/704' blocks record the dying victims (526,643,896) before the crash"
       file    = 'rts\Game\SelectedUnitsHandler.cpp'
       # Same statement as R1-001-dead-id-kept-in-selection, gated to the one frame in
       # which BAR's unit_dead.lua asks RemoveUnit to drop cluster 2's victims. The
       # cluster's lead reader was meant to isolate PushSparseUnitTallyByDef
       # (LuaUnsyncedRead.cpp:462) as the first dereference at GameFrame(705); measured,
       # the engine's own cursor reader reaches the freed ids first, because
       # CGame::UpdateUnsynced (Game.cpp:1405) runs between the deletion's sim frame
       # (704) and the next GameFrame on every leg, headless included.
       find    = '	if (selectedUnits.erase(unit->id)) {'
       repl    = "	if (gs->frameNum == 703) { DeleteDeathDependence(unit, DEPENDENCE_SELECTED); return; }`n	if (selectedUnits.erase(unit->id)) {"
       # MEASURED 5 Sep 2026 (control runs-v3/20260905-020811-check vs broken
       # runs-v3/20260905-022246-quick): '#B SELK 702/703/704' = 'selk 526,643,896'
       # (control: 702 same, 703/704 empty), last UI block '#B SELK 704'; h1 access
       # violation at f=704: SelectedUnitsHandler.cpp:885 CSelectedUnitsHandler::GetDefaultCmd
       # (the leader dereference) <- GuiHandler.cpp:1715 GetDefaultCommand <-
       # GuiHandler.cpp:1133 SetCursorIcon <- GuiHandler.cpp:1051 Update <- Game.cpp:1405
       # UpdateUnsynced <- Game.cpp:1436 Draw; measure.py UI-FILE SELK=34 L=209 EV=209,
       # SYNCED-FILE S=209 U=209; wrapper 'QUICK RESULT: FAIL-EXIT(-1003)', exit 1.
       # No expectedKinds: a FAIL-EXIT verdict carries no 'kinds:' part.
       sigName = 'cluster-2 victims freed while selected: dying ids recorded at SELK 703/704, then process death at f=704 in GetDefaultCmd' },
