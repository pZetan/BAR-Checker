    @{ name    = 'G4-lus-query-piece-off-by-one'
       cluster = 'G4 - Cob2Lua / LUS bridge traffic at volume; every piece a Lua unit script returns across the bridge is decoded one piece off'
       collector = "SD-stream wpn records (Spring.GetUnitWeaponVectors per weapon, chk3_oracle.lua:304-311) of the Lua-scripted units, plus the dump DumpKeep absWeaponPos/relAimFromPos/relWeaponMuzzlePos anchors"
       file    = 'rts\Sim\Units\Scripts\LuaUnitScript.cpp'
       find    = "	const float ret = lua_tonumber(L, -1);"
       repl    = "	const float ret = lua_tonumber(L, -1) + 1.0f;"
       # CLuaUnitScript::PopNumber decodes every query callin's return (QueryWeapon,
       # AimFromWeapon, QueryNanoPiece, QueryBuildInfo, TargetWeight). Guard-free:
       # GlobalSynced.h is not reachable from this translation unit (checked through
       # all 258 transitive headers), so gs->frameNum cannot be named here.
       # Lua-scripted units in this content (UnitScriptFactory.cpp:36 - any non-cob
       # extension loads a Lua unit script): armdecom (def 71, ROLES.lus side 1, 8
       # units) and armcom (def 52, commander role + the game's start commanders of
       # every Armada team) both name Units/ARMCOM_lus.lua. corpun (ROLES.lus side 2)
       # is Units/armguard.cob and corlab is Units/CORLAB.cob - COB, untouched by this
       # fault; the corlab-is-LUS G4 row is unprovable as worded and left for the user.
       # MEASURED 2 Sep 2026: exit 1, 1069 of 1653 blocks, first divergent block
       # '#B S 60' (the Armada/Cortex start commanders packed at the map centre fight
       # from f=0; 5 u lines of defs 52/182/308 differ in hp, projectile count 4 vs 3);
       # at '#B SD 240' all 24 wpn lines of the 8 armdecom (def 71) and all 6 of the
       # 2 team-0 armcom differ while their own u positions are identical (e.g. unit
       # 1450 w1 ctl 1552.354/-53.449/1098.363 vs brk 1548.790/-54.635/1106.645) and
       # all 24 wpn lines of the 8 corpun (def 440, COB) are identical; all 141 ph
       # lines identical; GameOver still delivered once.
       # (control runs-v3/20260902-144438-check vs broken runs-v3/20260902-162552-quick)
       # 7 Sep 2026: 'UnitUnloaded' removed from the list (operator-approved). It had moved in every sweep for these
       # faults only because the oracle's transport-load phase could load a bot the f=180 transfer-out phase had handed
       # to team 1 (sideOf[] never updated; fixed the same day: cargo must be on the transport's live team), which
       # changed the single unload line at EV 360 in the fault run. The fault itself never reaches the unload path
       # (Unit.cpp:826 transport-death release / :2756 DetachUnitCore: no LOS read, no unit-script query, COB
       # transports, position-independent). The case's own collector still moves in the 22:35 sweep of 7 Sep 2026.
       expectedKinds = @('f', 'pc', 'u', 'wpn', 'p', 'mt', 'cmd', 'rp', 't', 'w', 'q', 'hm', 'sel', 'los', 'ulife', 'ai', 'umf', 'FeatureCreated', 'FeatureDestroyed', 'ids', 'UnitCmdDone', 'UnitDestroyed', 'UnitIdle', 'UnitCreated', 'UnitEnteredWater', 'UnitFinished', 'selsorted', 'selcount', 'UnitEnteredLos', 'UnitEnteredRadar', 'UnitCommand/64', 'UnitDamaged/64', 'UnitLeftLos', 'UnitLeftRadar', 'UnitSeismicPing', 'grp', 'UnitEnteredAir', 'UnitLeftAir', 'GroupChanged', 'UnitLoaded', 'UnitStunned', 'UnitLeftWater', 'UnitFromFactory', 'TeamDied', 'midPos', 'xdir', 'zdir', 'ydir', 'absWeaponPos', 'oldSlowUpPos', 'heading', 'oldUpdatePos', 'relWeaponMuzzlePos', 'relAimPos', 'relMidPos', 'visible', 'relAimFromPos', 'physicalState', 'orderTarget->id', 'SleepingThreads', 'centerNormals', 'faceNormals', 'genState', 'heightmap', 'smoothMesh', 'WaitingThreads', 'SYNCRESPONSE')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'LUS units weapon vectors shift with the unit static; COB units unchanged' },
