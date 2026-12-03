    @{ name    = 'D7-suppress-underwater-bit'
       cluster = 'D7 - the UNDERWATER physical-state bit stops being reported'
       collector = 'E-view physicalState:, kept by DumpKeep - UNDERWATER is bit 2'
       file    = 'rts\Sim\Objects\SolidObject.cpp'
       # D7 was PARTIAL on "Underwater callins not subscribed". The P4-5 audit read
       # that as a guard one level too high - the callins are not how this is
       # recorded; DumpKeep retains physicalState: and UNDERWATER is bit 2 of it.
       # MEASURED BEFORE WRITING THE SIGNATURE: physicalState carries 14+ distinct
       # values, and the UNDERWATER bit is set in 1,155 of 1,415 records in
       # dump855-858 and 395 of 605 in dump1320-1323. Live, and varying.
       # Multiplying the condition by (gs->frameNum <= 600) stops the bit being set
       # after f=600 and leaves every other physical-state bit alone.
       find    = '	ps |= (PSTATE_BIT_UNDERWATER  * ((midPos.y +     radius) <  waterLevel));'
       repl    = '	ps |= (PSTATE_BIT_UNDERWATER  * ((midPos.y +     radius) <  waterLevel) * (gs->frameNum <= 600));'
       sig     = { param($ctl, $run)
                   ((Count-UnderwaterBit $ctl) -gt 0) -and
                   ((Count-UnderwaterBit $run) -lt (Count-UnderwaterBit $ctl)) }
       expectedKinds = @('f', 'pc', 'u', 'wpn', 'p', 'mt', 'rp', 't', 'cmd', 'w', 'q', 'sel', 'FeatureCreated', 'FeatureDestroyed', 'selsorted', 'ids', 'UnitCmdDone', 'UnitDestroyed', 'UnitDamaged/64', 'UnitCommand/64', 'UnitSeismicPing', 'grp', 'UnitLeftRadar', 'UnitEnteredRadar', 'UnitLeftLos', 'UnitEnteredLos', 'selcount', 'UnitIdle', 'GroupChanged', 'UnitEnteredAir', 'UnitLeftAir', 'xdir', 'zdir', 'midPos', 'absWeaponPos', 'oldSlowUpPos', 'oldUpdatePos', 'heading', 'ydir', 'relWeaponMuzzlePos', 'physicalState', 'relAimFromPos', 'relAimPos', 'relMidPos', 'visible', 'SleepingThreads', 'centerNormals', 'faceNormals', 'genState', 'heightmap', 'smoothMesh', 'orderTarget->id', 'WaitingThreads', 'SYNCRESPONSE')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'fewer physicalState records carry the UNDERWATER bit than the control' },

