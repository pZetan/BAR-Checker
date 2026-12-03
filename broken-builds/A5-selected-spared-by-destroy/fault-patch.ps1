    @{ name    = 'A5-selected-spared-by-destroy'
       cluster = 'A5 - units destroyed while selected (cursor live); the engine mishandles destroy-while-selected'
       collector = 'S/U/L unit liveness records (u-record presence) plus the wrapper''s exit arm'
       file    = 'rts\Lua\LuaSyncedCtrl.cpp'
       # CHECKER-SIDE FIX CAME FIRST. The f=900 'kill-selected' phase killed
       # units[1..12] while the standing selection (the churn's f=890 tick) held
       # the slice starting at index 12 - no unit ever died selected. The phase
       # now kills 12 units from that same slice formula, recomputed synced-side
       # (synced code must not read unsynced selection). Re-baselined; control
       # PASS. Side effect: the new slice spares the old victims, so team 0 now
       # survives to S 960 (202 units) and dies 960-1080; the f=960 recycle
       # kill-30 half is live content again.
       find    = "int LuaSyncedCtrl::DestroyUnit(lua_State* L)`n{`n`tCUnit* unit = ParseUnit(L, __func__, 1);"
       repl    = "int LuaSyncedCtrl::DestroyUnit(lua_State* L)`n{`n`tCUnit* unit = ParseUnit(L, __func__, 1);`n`tif (unit != nullptr && gs->frameNum > 600 && unit->isSelected) return 0;"
       # MEASURED 2 Sep 2026: at #B S 960 the broken run holds 3 u records absent
       # from control (ids 3427,3992,31605) - ground-truth selected-at-kill units,
       # since the fault's own isSelected condition spared them (3 of 12 targets
       # were selected at kill time; combat list drift between the f=890 selection
       # and the f=900 kill left the other 9 unselected). Downstream the spared
       # units corrupt KillTeam(team 1) at f=1250: crash in
       # CEngineOutHandler::DestroySkirmishAI (EngineOutHandler.cpp:575); control
       # PASSes, so the crash is fault-caused. Wrapper FAIL-EXIT(-1003), exit 1
       # (control runs-v3/20260902-073244-check vs broken
       # runs-v3/20260902-073626-quick).
       sigName = 'selected kill targets survive (liveness records move at S 960) and the endgame team kill crashes; exit arm FAIL' },
