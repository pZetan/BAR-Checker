    @{ name    = 'W10-stale-weapon-vectors'
       cluster = 'W10 / O001 / O025 / E2 / E5 - slept weapon keeps stale aimFrom/muzzle vectors'
       collector = 'E-view weapon vectors + downstream SYNC'
       # SIGNATURE: the E view's per-weapon vectors must actually differ. A FAIL
       # alone proves nothing about WHICH collector saw it - every one of these
       # defects perturbs combat from f=600 and that propagates into every stream,
       # so all four first differ at the same block. Only the signature attributes.
       sig     = { param($ctl, $run) (Compare-Vectors $ctl $run) -gt 0 }
       expectedKinds = @('f', 'pc', 'u', 'wpn', 'p', 'mt', 'rp', 't', 'cmd', 'w', 'q', 'sel', 'ulife', 'los', 'FeatureCreated', 'FeatureDestroyed', 'selsorted', 'selcount', 'UnitCmdDone', 'ids', 'UnitCommand/64', 'UnitDestroyed', 'UnitDamaged/64', 'UnitLeftLos', 'UnitEnteredLos', 'UnitSeismicPing', 'grp', 'UnitLeftRadar', 'UnitIdle', 'UnitEnteredRadar', 'GroupChanged', 'UnitEnteredAir', 'UnitLeftAir', 'midPos', 'xdir', 'zdir', 'absWeaponPos', 'oldSlowUpPos', 'oldUpdatePos', 'ydir', 'heading', 'relWeaponMuzzlePos', 'relAimFromPos', 'relAimPos', 'relMidPos', 'visible', 'physicalState', 'SleepingThreads', 'faceNormals', 'genState', 'heightmap', 'smoothMesh', 'orderTarget->id', 'WaitingThreads', 'centerNormals', 'SYNCRESPONSE')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'E-view weapon-vector records differ'
       file    = 'rts\Sim\Weapons\Weapon.cpp'
       find    = "	relAimFromPos = owner->script->GetPiecePos(aimFromPiece);"
       repl    = "	if (owner != nullptr && (owner->id % 7) == 0 && gs->frameNum > 600) return;`n	relAimFromPos = owner->script->GetPiecePos(aimFromPiece);" },

