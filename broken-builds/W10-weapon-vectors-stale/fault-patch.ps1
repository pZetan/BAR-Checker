    @{ name    = 'W10-weapon-vectors-stale'
       cluster = 'FW-W10 / sim-units#3 / sim-wpn-proj-feat#1 - the per-weapon vectors are not refreshed and go stale'
       collector = 'SD wpn record: per-weapon aimFrom/muzzle/dir vectors, and the E-view dump fields'
       file    = 'rts\Sim\Weapons\Weapon.cpp'
       # "stale vectors" stated literally: after f=600 UpdateWeaponVectors returns before
       # recomputing anything, so every weapon keeps the vectors it had at f=600 while the
       # units carrying them keep moving.
       find    = '	relAimFromPos = owner->script->GetPiecePos(aimFromPiece);'
       repl    = '	if (gs->frameNum > 600) return; relAimFromPos = owner->script->GetPiecePos(aimFromPiece);'
       sig     = { param($ctl, $run)
                   (Count-WpnVectorDiff $ctl $run) -gt 0 }
       expectedKinds = @('f', 'pc', 'u', 'wpn', 'p', 'mt', 'rp', 't', 'cmd', 'w', 'q', 'los', 'sel', 'ulife', 'FeatureCreated', 'FeatureDestroyed', 'selsorted', 'UnitCmdDone', 'UnitCommand/64', 'UnitDestroyed', 'ids', 'UnitLeftLos', 'UnitDamaged/64', 'UnitEnteredLos', 'UnitLeftRadar', 'UnitSeismicPing', 'UnitEnteredRadar', 'grp', 'UnitIdle', 'selcount', 'UnitEnteredAir', 'GroupChanged', 'UnitLeftAir', 'relWeaponMuzzlePos', 'absWeaponPos', 'midPos', 'relAimFromPos', 'xdir', 'zdir', 'oldSlowUpPos', 'oldUpdatePos', 'heading', 'ydir', 'visible', 'relAimPos', 'relMidPos', 'physicalState', 'SleepingThreads', 'centerNormals', 'faceNormals', 'genState', 'heightmap', 'orderTarget->id', 'smoothMesh', 'WaitingThreads', 'SYNCRESPONSE')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)   # 1 Oct 2026 (ruling 37): umf trimmed - unmoved today, side effects of 8 Sep (restored_cause.txt); the case's own record moves (logs/reprove)
       sigName = 'the per-weapon vector columns froze while the units kept moving' },

