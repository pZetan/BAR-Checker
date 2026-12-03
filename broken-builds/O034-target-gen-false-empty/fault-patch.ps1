    @{ name    = 'O034-target-gen-false-empty'
       cluster = 'O034 / O089 / E7 (of the 18, plus the fault-triggers row) - superquad-reject fast path returns a false empty'
       collector = 'SYNC: a weapon that never acquires changes projectiles, health and deaths'
       file    = 'rts\Game\GameHelper.cpp'
       find    = '	const float aimPosHeight = weapon->aimFromPos.y;'
       repl    = '	if (gs->frameNum > 600 && (weaponOwner->id % 5) == 0) { targets.clear(); return 0; }' + [char]10 + '	const float aimPosHeight = weapon->aimFromPos.y;'
       sig     = { param($ctl, $run) (Count-StreamDiff $ctl $run '#B S ') -gt 0 }
       expectedKinds = @('f', 'pc', 'u', 'wpn', 'p', 'rp', 't', 'mt', 'w', 'cmd', 'q', 'sel', 'los', 'ulife', 'FeatureCreated', 'FeatureDestroyed', 'selsorted', 'selcount', 'UnitCommand/64', 'ids', 'UnitCmdDone', 'UnitDestroyed', 'UnitSeismicPing', 'UnitDamaged/64', 'grp', 'UnitEnteredLos', 'UnitIdle', 'UnitLeftLos', 'UnitLeftWater', 'GroupChanged', 'UnitEnteredRadar', 'UnitLeftRadar', 'UnitEnteredAir', 'midPos', 'xdir', 'zdir', 'absWeaponPos', 'oldSlowUpPos', 'oldUpdatePos', 'heading', 'ydir', 'relWeaponMuzzlePos', 'relAimFromPos', 'visible', 'relAimPos', 'relMidPos', 'physicalState', 'SleepingThreads', 'centerNormals', 'faceNormals', 'genState', 'heightmap', 'smoothMesh', 'orderTarget->id', 'WaitingThreads', 'SYNCRESPONSE')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)   # 1 Oct 2026 (ruling 37): UnitEnteredWater trimmed - unmoved today, side effects of 8 Sep (restored_cause.txt); the case's own record moves (logs/reprove)
       sigName = 'the SYNCED projection differs (measured: 87,721 differing S lines)' },
