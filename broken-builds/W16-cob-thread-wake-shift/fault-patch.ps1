    @{ name    = 'W16-cob-thread-wake-shift'
       cluster = 'FW-W16 / O044 / game-pipeline#2 / sim-misc#4 / G3 - COB thread scheduling state is wrong'
       collector = 'E-view CobEngine thread state - the SleepingThreads count and list'
       file    = 'rts\Sim\Units\Scripts\CobEngine.cpp'
       # Sleeping COB threads wake one tick late. That is a scheduling defect, not a
       # value corruption, and it lands exactly where the cluster says its evidence
       # is: the dump's CobEngine section, which records SleepingThreads (1369 in the
       # baseline) plus the per-thread wake-time/id list. No gs needed.
       # sim-cob#2 is in this cluster but is NOT claimed: its own record marks it
       # UNCOV because reaching it needs edge content the run prohibits.
       find    = '		if (zzzThread->GetWakeTime() >= currentTime)'
       repl    = '		if (zzzThread->GetWakeTime() + 1 >= currentTime)'
       sig     = { param($ctl, $run) (Count-CobSleepDiff $ctl $run) -gt 0 }
       expectedKinds = @('f', 'pc', 'u', 'wpn', 'p', 'mt', 'cmd', 'rp', 't', 'w', 'q', 'sel', 'los', 'ulife', 'umf', 'FeatureCreated', 'FeatureDestroyed', 'ids', 'selsorted', 'selcount', 'UnitCmdDone', 'UnitDestroyed', 'UnitEnteredLos', 'UnitEnteredRadar', 'UnitCommand/64', 'UnitDamaged/64', 'UnitLeftLos', 'UnitLeftRadar', 'UnitIdle', 'grp', 'UnitSeismicPing', 'UnitEnteredAir', 'UnitFinished', 'UnitEnteredWater', 'UnitLeftAir', 'UnitStunned', 'UnitLoaded', 'GroupChanged', 'UnitLeftWater', 'UnitFromFactory', 'UnitUnloaded', 'midPos', 'xdir', 'zdir', 'ydir', 'absWeaponPos', 'oldSlowUpPos', 'relWeaponMuzzlePos', 'heading', 'oldUpdatePos', 'relAimFromPos', 'relAimPos', 'relMidPos', 'visible', 'physicalState', 'orderTarget->id', 'SleepingThreads', 'centerNormals', 'faceNormals', 'genState', 'heightmap', 'smoothMesh', 'WaitingThreads', 'SYNCRESPONSE')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)   # 1 Oct 2026 (ruling 37): UnitCreated trimmed - unmoved today, side effects of 8 Sep (restored_cause.txt); the case's own record moves (logs/reprove)
       sigName = 'the CobEngine SleepingThreads count moved at a checkpoint' },

    # ---------------------------------------------------------------- P4-1 batch 1
    # The two largest unproven clusters. Both injections state the finding literally
    # rather than approximating it, which is the standard the earlier ten were held to.
