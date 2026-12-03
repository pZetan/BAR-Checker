    @{ name    = 'G1-cob-rand-returns-min'
       cluster = 'G1 - COB RAND at volume; the RAND opcode returns its lower bound without drawing from the synced generator'
       collector = "dump DumpKeep 'genState: ' anchor - gsRNG.GetGenState() printed by DumpState.cpp, five samples per dump (chk3-run.ps1:174) - plus the S-stream u records of every later synced-RNG consumer"
       file    = 'rts\Sim\Units\Scripts\CobThread.cpp'
       find    = "				r3 = gsRNG.NextInt(r2 - r1 + 1) + r1;"
       repl    = "				r3 = (gs->frameNum > 600) ? r1 : (gsRNG.NextInt(r2 - r1 + 1) + r1);"
       # Path: every armpw/corak StopMoving() starts Animate(), whose first
       # statement is RAND(1,100) (scripts/Units/armpw.bos:385, corak.bos:429), so
       # the opcode runs on every halt of every bot in combat, past f=600 too.
       # MEASURED 2 Sep 2026: exit 1, 818 of 1653 blocks, first divergent block
       # '#B S 660' ('#B S 0'..'#B S 600' identical); all 10 genState anchor lines
       # differ (855-858: 1973925822037199921 -> 4934614484433225972 first line;
       # 1320-1323: 5526589778226175052 -> 946156024597485645 first line); all 141
       # ph lines identical; GameOver still delivered once.
       # (control runs-v3/20260902-144438-check vs broken runs-v3/20260902-161841-quick)
       expectedKinds = @('f', 'pc', 'u', 'wpn', 'p', 'mt', 'rp', 't', 'cmd', 'w', 'q', 'sel', 'los', 'ulife', 'FeatureCreated', 'FeatureDestroyed', 'selsorted', 'selcount', 'UnitCmdDone', 'UnitCommand/64', 'ids', 'UnitDestroyed', 'UnitDamaged/64', 'UnitSeismicPing', 'grp', 'UnitLeftLos', 'UnitEnteredLos', 'UnitLeftRadar', 'UnitEnteredRadar', 'UnitIdle', 'GroupChanged', 'UnitLeftWater', 'UnitLeftAir', 'midPos', 'xdir', 'zdir', 'absWeaponPos', 'oldSlowUpPos', 'oldUpdatePos', 'heading', 'ydir', 'relWeaponMuzzlePos', 'relAimFromPos', 'visible', 'relAimPos', 'relMidPos', 'physicalState', 'SleepingThreads', 'centerNormals', 'faceNormals', 'genState', 'heightmap', 'orderTarget->id', 'smoothMesh', 'WaitingThreads', 'SYNCRESPONSE')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'the dump genState anchor moves from the first post-600 dump; S diverges at 660' },
