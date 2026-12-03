    @{ name    = 'W5-wrong-attacker'
       cluster = 'W5 / OC-C4f / C7 - unsynced subscriber handed the WRONG attacker for a death'
       collector = 'event stream ARGUMENTS (UnitDestroyed attacker fields)'
       sig     = { param($ctl, $run) (Count-NilAttacker $run) -gt (Count-NilAttacker $ctl) }
       expectedKinds = @('f', 'pc', 'u', 'wpn', 'p', 'mt', 't', 'rp', 'cmd', 'w', 'q', 'sel', 'los', 'FeatureCreated', 'FeatureDestroyed', 'selsorted', 'UnitDestroyed', 'UnitCmdDone', 'UnitCommand/64', 'ids', 'UnitDamaged/64', 'UnitSeismicPing', 'grp', 'UnitLeftLos', 'selcount', 'UnitLeftRadar', 'UnitEnteredLos', 'UnitEnteredRadar', 'UnitIdle', 'GroupChanged', 'UnitEnteredAir', 'midPos', 'xdir', 'zdir', 'absWeaponPos', 'oldSlowUpPos', 'oldUpdatePos', 'heading', 'ydir', 'relWeaponMuzzlePos', 'relAimFromPos', 'relAimPos', 'relMidPos', 'SleepingThreads', 'centerNormals', 'faceNormals', 'heightmap', 'smoothMesh', 'genState', 'physicalState', 'orderTarget->id', 'visible', 'WaitingThreads', 'SYNCRESPONSE')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'more UnitDestroyed lines carry a nil attacker'
       file    = 'rts\Sim\Units\Unit.cpp'
       find    = '	eventHandler.UnitDestroyed(this, attacker, weaponDefID);'
       repl    = '	eventHandler.UnitDestroyed(this, (gs->frameNum > 600) ? nullptr : attacker, weaponDefID);' },

