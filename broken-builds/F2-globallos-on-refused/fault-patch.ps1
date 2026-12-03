    @{ name    = 'F2-globallos-on-refused'
       cluster = 'F2 - globalLOS / spectator full-view toggle mid-pass; the full-view ON write is refused'
       collector = "S-stream 'ph 2 globallos' phase record (chk3_oracle.lua:140 via :417) plus the per-allyteam 8x8 los grid line for allyteam 2 (chk3_oracle.lua:248)"
       file    = 'rts\Lua\LuaSyncedCtrl.cpp'
       find    = "	losHandler->SetGlobalLOS(allyTeam, luaL_checkboolean(L, 2));"
       repl    = "	if (luaL_checkboolean(L, 2) && gs->frameNum < 600) luaL_error(L, `"bad allyTeam`");
	losHandler->SetGlobalLOS(allyTeam, luaL_checkboolean(L, 2));"
       # Guard INVERTED (< 600): the phase under test runs at f=2, and BAR's
       # game_end.lua:380 issues its own SetGlobalLos(winner, true) after the
       # f=1250 endgame-kill - guard-free would also break that path.
       # MEASURED 2 Sep 2026: exit 1, 1061 of 1653 blocks, first divergent block
       # '#B S 60' ('#B S 0' identical): 'ph 2 globallos ok' -> 'ph 2 globallos
       # FAILED'; 'los 2' from the all-true 101101... to the sparse mask of team
       # 2's single unit, 220 of 221 'los 2' lines differ; exactly those 2 of the
       # 4860 lines in S 60 differ. The other 140 ph lines are identical.
       # (control runs-v3/20260902-144438-check vs broken runs-v3/20260902-155624-quick)
       expectedKinds = @('f', 'pc', 'u', 'wpn', 'p', 'mt', 'cmd', 'rp', 't', 'w', 'los', 'q', 'sel', 'ulife', 'umf', 'ph', 'FeatureCreated', 'FeatureDestroyed', 'ids', 'UnitEnteredLos', 'UnitEnteredRadar', 'selsorted', 'selcount', 'UnitCmdDone', 'UnitDestroyed', 'UnitLeftLos', 'UnitDamaged/64', 'UnitLeftRadar', 'UnitCommand/64', 'UnitIdle', 'grp', 'UnitSeismicPing', 'UnitFinished', 'UnitEnteredWater', 'UnitEnteredAir', 'UnitLeftAir', 'GroupChanged', 'UnitLeftWater', 'UnitFromFactory', 'zdir', 'xdir', 'midPos', 'ydir', 'absWeaponPos', 'oldSlowUpPos', 'oldUpdatePos', 'heading', 'relWeaponMuzzlePos', 'relAimFromPos', 'relAimPos', 'relMidPos', 'visible', 'physicalState', 'SleepingThreads', 'centerNormals', 'faceNormals', 'genState', 'heightmap', 'orderTarget->id', 'smoothMesh', 'WaitingThreads', 'SYNCRESPONSE')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)   # 1 Oct 2026 (ruling 37): UnitCreated, UnitLoaded, UnitStunned trimmed - unmoved today, side effects of 8 Sep (restored_cause.txt); the case's own record moves (logs/reprove)
       sigName = 'the globallos phase record flips ok -> FAILED at S 60' },
       # Also proves the queued row 'CODE-ENUMERATED: scripted-action outcome markers' (chk3_oracle.lua:140-143): the ph marker alone moves the wrapper digest of chk_results|#B S 60 off its pin.
