    @{ name    = 'E3B-stockpiler-spared-by-destroy'
       cluster = 'E3/E4 - silo death inside the stockpile window; the engine spares stockpiling units from destruction'
       collector = 'S/U/L liveness records and EV deliveries from the f=330 death on'
       file    = 'rts\Lua\LuaSyncedCtrl.cpp'
       find    = "int LuaSyncedCtrl::DestroyUnit(lua_State* L)`n{`n`tCUnit* unit = ParseUnit(L, __func__, 1);"
       repl    = "int LuaSyncedCtrl::DestroyUnit(lua_State* L)`n{`n`tCUnit* unit = ParseUnit(L, __func__, 1);`n`tif (unit != nullptr && gs->frameNum > 300 && unit->stockpileWeapon != nullptr) return 0;"
       # MEASURED 2 Sep 2026: exit 1, 1054 of 1653 blocks, first #B EV 360. The
       # corsilo (def 475) is dead in control and ALIVE in broken at S 360/600/
       # 900; the transport killed in the same phase (no stockpileWeapon) still
       # dies, so the fault is scoped to the stockpile window. (control
       # runs-v3/20260902-121848-check vs broken runs-v3/20260902-124602-quick)
       # 7 Sep 2026: 'UnitFinished' and 'UnitFromFactory' dropped from the footprint. Measured (runs-v3/
       # 20260907-140231-quick vs control 120956-check, and the same in the sweep): the build still fails on
       # 1112 of 1781 blocks from EV 360, but those two kinds moved only while the drift also changed unit
       # ids ('UnitFinished 4749 182 1' vs '18640' in EV 1140, the late Gaia units at 12960); with the Gaia
       # solar group of f=960 the ids coincide again and the one factory unit that still finishes late
       # (29245, EV 1560 -> EV 1680) is the same text in another block, which the file-level kind count
       # (MovedKinds) does not see. Verified on the pre-redo oracle in a spare copy: the old footprint.
       expectedKinds = @('f', 'pc', 'u', 'wpn', 'p', 'mt', 'rp', 'cmd', 't', 'w', 'q', 'sel', 'ulife', 'los', 'umf', 'FeatureCreated', 'FeatureDestroyed', 'selsorted', 'selcount', 'UnitCmdDone', 'ids', 'UnitDestroyed', 'UnitCommand/64', 'UnitEnteredLos', 'UnitEnteredRadar', 'UnitDamaged/64', 'UnitLeftLos', 'UnitLeftRadar', 'UnitIdle', 'grp', 'UnitSeismicPing', 'UnitEnteredAir', 'GroupChanged', 'UnitLeftAir', 'UnitEnteredWater', 'UnitLeftWater', 'StockpileChanged', 'TeamDied', 'xdir', 'zdir', 'midPos', 'absWeaponPos', 'oldSlowUpPos', 'oldUpdatePos', 'heading', 'ydir', 'relWeaponMuzzlePos', 'relAimFromPos', 'visible', 'relAimPos', 'relMidPos', 'physicalState', 'orderTarget->id', 'SleepingThreads', 'centerNormals', 'faceNormals', 'genState', 'heightmap', 'smoothMesh', 'WaitingThreads', 'SYNCRESPONSE')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'the in-window silo death never happens; liveness and event records move from EV 360 on' },
