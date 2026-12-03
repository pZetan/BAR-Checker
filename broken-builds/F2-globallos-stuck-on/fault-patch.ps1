    @{ name    = 'F2-globallos-stuck-on'
       cluster = 'F2 - globalLOS toggle mid-pass; LOS reads become an all-true constant'
       collector = 'S-stream per-allyteam 8x8 los grid (chk3_oracle.lua:248)'
       file    = 'rts\Lua\LuaSyncedCtrl.cpp'
       find    = "	losHandler->SetGlobalLOS(allyTeam, luaL_checkboolean(L, 2));
	return 0;"
       repl    = "	losHandler->SetGlobalLOS(allyTeam, luaL_checkboolean(L, 2) || (gs->frameNum >= 0));
	return 0;"
       # MEASURED 2 Sep 2026: exit 1, 876 of 1653 blocks, first EV 60; the grid
       # moved 236 of 2873 los lines - allyteam 0 near-all-true at S 660 vs
       # sparse control. THE PROVING BUILD for the F2 all-true row. (control
       # runs-v3-20260902-134309-check vs broken runs-v3-20260902-135803-quick)
       # 7 Sep 2026: 'UnitUnloaded' removed from the list (operator-approved). It had moved in every sweep for these
       # faults only because the oracle's transport-load phase could load a bot the f=180 transfer-out phase had handed
       # to team 1 (sideOf[] never updated; fixed the same day: cargo must be on the transport's live team), which
       # changed the single unload line at EV 360 in the fault run. The fault itself never reaches the unload path
       # (Unit.cpp:826 transport-death release / :2756 DetachUnitCore: no LOS read, no unit-script query, COB
       # transports, position-independent). The case's own collector still moves in the 22:35 sweep of 7 Sep 2026.
       expectedKinds = @('f', 'pc', 'u', 'wpn', 'p', 'mt', 'cmd', 'rp', 't', 'w', 'los', 'q', 'sel', 'ulife', 'umf', 'FeatureCreated', 'FeatureDestroyed', 'ids', 'UnitEnteredLos', 'UnitEnteredRadar', 'selsorted', 'selcount', 'UnitCmdDone', 'UnitDestroyed', 'UnitLeftLos', 'UnitLeftRadar', 'UnitCommand/64', 'UnitDamaged/64', 'UnitIdle', 'grp', 'UnitSeismicPing', 'UnitFinished', 'UnitCreated', 'UnitEnteredWater', 'UnitEnteredAir', 'UnitLeftAir', 'UnitLeftWater', 'UnitLoaded', 'UnitStunned', 'GroupChanged', 'UnitFromFactory', 'xdir', 'zdir', 'midPos', 'absWeaponPos', 'ydir', 'oldUpdatePos', 'heading', 'oldSlowUpPos', 'relWeaponMuzzlePos', 'relAimFromPos', 'visible', 'relAimPos', 'relMidPos', 'physicalState', 'orderTarget->id', 'SleepingThreads', 'centerNormals', 'faceNormals', 'genState', 'heightmap', 'smoothMesh', 'WaitingThreads', 'SYNCRESPONSE')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'the los grid saturates toward all-true from frame 2' },
