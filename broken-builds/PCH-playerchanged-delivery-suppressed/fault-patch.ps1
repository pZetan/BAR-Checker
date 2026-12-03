    @{ name    = 'PCH-playerchanged-delivery-suppressed'
       cluster = 'CODE-ENUMERATED row 721 - player-state change deliveries (EVPERLEG PlayerChanged)'
       collector = "raw 'PlayerChanged <p>' lines in the aggregated '#B EVPERLEG all' block (chk3_oracle_ui.lua:135) vs this leg's own baseline"
       file    = 'rts\Lua\LuaHandle.cpp'
       find    = "void CLuaHandle::PlayerChanged(int playerID)`n{`n	RECOIL_DETAILED_TRACY_ZONE;`n	LUA_CALL_IN_CHECK(L);"
       repl    = "void CLuaHandle::PlayerChanged(int playerID)`n{`n	RECOIL_DETAILED_TRACY_ZONE;`n	LUA_CALL_IN_CHECK(L);`n	if (gs->frameNum > 600) return;"
       # CLuaHandle::PlayerChanged (LuaHandle.cpp:992-1008) is the one Lua entry every
       # dispatcher reaches (Player.cpp:120/144, NetCommands.cpp:1308/1370,
       # UnsyncedGameCommands.cpp:1159/1215 all go through eventHandler.PlayerChanged);
       # past f=600 no Lua handle hears a player change.
       # MEASURED 3 Sep 2026: exit 1, 19 of 1653 blocks. The declared surface moved:
       # '#B EVPERLEG all' carries 2231 PlayerChanged lines in the control and 3 in the
       # broken run (the second EVPERLEG occurrence, 1734 constant lines, is unchanged).
       # OBSERVED side effect, cause not established: from '#B EV 1020' on (team 0 dies
       # at f=1020 and the local player turns spectator) the FeatureCreated and
       # FeatureDestroyed deliveries arrive twice each in the broken run (EV 1080: 167
       # unique lines, 334 total), 17 EV blocks; every S/U/L/dump block identical; all ph
       # lines ok. (control baseline-v3 of runs-v3/20260903-000222-check vs broken
       # runs-v3/20260903-005340-quick)
       expectedKinds = @('PlayerChanged', 'FeatureCreated', 'FeatureDestroyed', 'UnitDestroyed')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'PlayerChanged deliveries vanish from the per-leg block after f=600' },
