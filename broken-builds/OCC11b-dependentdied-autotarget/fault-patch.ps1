    @{ name    = 'OCC11b-dependentdied-autotarget'
       cluster = 'OC-C11b (of the 18) - DependentDied reaches AutoTarget / a spatial query'
       collector = 'SYNC: a retarget picks a victim base could not have picked'
       file    = 'rts\Sim\Weapons\Weapon.cpp'
       find    = '	if (o == currentTarget.unit)      { DropCurrentTarget(); }'
       repl    = '	if (o == currentTarget.unit)      { DropCurrentTarget(); if (gs->frameNum > 600) AutoTarget(); }'
       # WAS: (Count-StreamDiff $ctl $run '#B S ') -gt 0, 'the SYNCED projection differs'.
       # That interrogated a stream which CANNOT carry the evidence: weapon targets come from
       # Spring.GetUnitWeaponTarget(), recorded only by projectSyncedDeep into '#B SD'. The
       # light '#B S' projection has no target field at all. The old signature scored
       # DETECTED-UNATTRIBUTED against a detection that was correctly attributed all along
       # (it failed on 'chk_results|#B SD 720'). This replacement is NARROWER: not any SD
       # difference, but a wpn line whose TARGET column moved - which is the finding itself.
       sig     = { param($ctl, $run) (Count-WpnTargetDiff $ctl $run) -gt 0 }
       expectedKinds = @('f', 'pc', 'u', 'wpn', 'p', 'mt', 'rp', 't', 'cmd', 'w', 'q', 'sel', 'los', 'ulife', 'FeatureCreated', 'FeatureDestroyed', 'selsorted', 'selcount', 'UnitCmdDone', 'UnitCommand/64', 'ids', 'UnitDestroyed', 'UnitDamaged/64', 'UnitSeismicPing', 'grp', 'UnitLeftLos', 'UnitIdle', 'UnitEnteredLos', 'UnitLeftRadar', 'UnitEnteredRadar', 'UnitLeftAir', 'GroupChanged', 'UnitEnteredAir', 'midPos', 'xdir', 'zdir', 'absWeaponPos', 'oldSlowUpPos', 'oldUpdatePos', 'heading', 'ydir', 'relWeaponMuzzlePos', 'relAimFromPos', 'relAimPos', 'relMidPos', 'physicalState', 'visible', 'SleepingThreads', 'centerNormals', 'faceNormals', 'genState', 'heightmap', 'smoothMesh', 'orderTarget->id', 'WaitingThreads', 'SYNCRESPONSE')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'a weapon target changed (wpn target column differs in the SD projection)' },
