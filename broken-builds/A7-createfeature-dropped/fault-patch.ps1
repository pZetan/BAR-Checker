    @{ name    = 'A7-createfeature-dropped'
       cluster = 'A7 / L2 - feature/wreck churn: Lua feature creation silently produces nothing'
       collector = 'S/U f-records and EV FeatureCreated deliveries vs embedded baseline'
       file    = 'rts\Lua\LuaSyncedCtrl.cpp'
       # Makes LuaSyncedCtrl::CreateFeature return 0 (no feature created) past
       # f=300 - the guard sits below the f=330 churn (the earliest scripted
       # CreateFeature content) and above load-time feature placement. gs
       # resolves in this TU.
       find    = "int LuaSyncedCtrl::CreateFeature(lua_State* L)`n{`n`tconst FeatureDef* featureDef = nullptr;"
       repl    = "int LuaSyncedCtrl::CreateFeature(lua_State* L)`n{`n`tif (gs->frameNum > 300) return 0;`n`tconst FeatureDef* featureDef = nullptr;"
       # MEASURED 2 Sep 2026: exit 1, 851 of 1653 blocks differ, first #B EV 360.
       # FeatureCreated deliveries 342 ctl vs 280 brk (the churn's 40 armpw_dead
       # + 22 other BAR Lua creations past f=300); FeatureDestroyed 129 vs 129 at
       # that block; the corpse row holds 41 features ctl vs 1 brk at S 360;
       # f-records 4815 vs 4753. Proves three vetted rows (the two churn-phase
       # rows and the EV-deliveries row). Control runs-v3/20260902-085248-check
       # vs broken runs-v3/20260902-085044-quick.
       expectedKinds = @('f', 'pc', 'u', 'wpn', 'p', 'mt', 'rp', 'cmd', 't', 'w', 'q', 'sel', 'los', 'ulife', 'umf', 'FeatureCreated', 'FeatureDestroyed', 'ids', 'selsorted', 'selcount', 'UnitCmdDone', 'UnitEnteredLos', 'UnitCommand/64', 'UnitDestroyed', 'UnitEnteredRadar', 'UnitDamaged/64', 'UnitLeftLos', 'UnitLeftRadar', 'grp', 'UnitSeismicPing', 'UnitIdle', 'UnitEnteredAir', 'GroupChanged', 'UnitLeftAir', 'UnitLeftWater', 'midPos', 'xdir', 'zdir', 'absWeaponPos', 'oldSlowUpPos', 'oldUpdatePos', 'heading', 'ydir', 'relWeaponMuzzlePos', 'relAimFromPos', 'relAimPos', 'relMidPos', 'visible', 'physicalState', 'SleepingThreads', 'centerNormals', 'faceNormals', 'genState', 'heightmap', 'smoothMesh', 'orderTarget->id', 'WaitingThreads', 'SYNCRESPONSE')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'the churn corpse row never appears; FeatureCreated deliveries and f-records drop together' },
