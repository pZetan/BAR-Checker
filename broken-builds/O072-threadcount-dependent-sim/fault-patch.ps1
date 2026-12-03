    @{ name    = 'O072-threadcount-dependent-sim'
       cluster = 'O072 / OC-C11e (both of the 18) - a synced result that depends on worker count'
       collector = 'LEG AGREEMENT - the headless legs must disagree'
       file    = 'rts\Sim\Units\UnitHandler.cpp'
       # anchored to the LOOP HEADER so it is unique: the bare line is a substring
       # of the 3-tab version in SlowUpdateUnits, which is how it landed twice.
       find    = '	for (size_t i = 0; i < activeUnitCount; ++i) {' + [char]10 + '		CUnit* unit = activeUnits[i];'
       repl    = '	for (size_t i = 0; i < activeUnitCount; ++i) {' + [char]10 + '		CUnit* unit = activeUnits[i];' + [char]10 + '		if (gs->frameNum > 600 && (unit->id % 11) == 0) unit->experience += 0.0001f * ThreadPool::GetNumThreads();'
       needsFullMatrix = $true
       sigOut  = { param($out)
                  # ONLY A REAL COMPARISON COUNTS. Compare-Legs has four non-null
                  # returns and all four contain 'LEGS h1/h4': a first differing
                  # block, a missing block, 'NO comparable blocks', and 'not
                  # comparable' - the last meaning THE LEG NEVER RAN. The bare
                  # match accepted all four, so a starved leg scored CONFIRMED.
                  ($out -match "LEGS h1/h4: (first differing block|'[^']*' missing)") -or
                  ($out -match "LEGS h1/h32: (first differing block|'[^']*' missing)") }
       expectedKinds = @('f', 'pc', 'u', 'wpn', 'p', 'w', 'mt', 'q', 'cmd', 'rp', 'sel', 'selsorted', 'FeatureCreated', 'FeatureDestroyed', 'ids', 'UnitSeismicPing', 'UnitDamaged/64', 'UnitCmdDone', 'UnitEnteredLos', 'UnitLeftLos', 'UnitEnteredRadar', 'UnitLeftRadar', 'UnitIdle', 'midPos', 'xdir', 'zdir', 'absWeaponPos', 'oldSlowUpPos', 'oldUpdatePos', 'heading', 'ydir', 'relWeaponMuzzlePos', 'relAimFromPos', 'SleepingThreads', 'genState', 'relAimPos', 'relMidPos', 'physicalState', 'WaitingThreads', 'SYNCRESPONSE', 't', 'ulife', 'selcount', 'UnitDestroyed', 'UnitCommand/64', 'grp', 'GroupChanged', 'UnitEnteredAir', 'UnitLeftAir', 'visible', 'centerNormals', 'faceNormals', 'heightmap', 'smoothMesh', 'orderTarget->id')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'legs disagree (the cross-leg collector fires)' },

    # readme.md: "missing checkpoints or process death = FAIL". That detector was
    # VACUOUS and nothing here caught it - the wrapper read its legs' exit codes through
    # Start-Process -PassThru, which returns $null for ExitCode whenever stdout is
    # redirected, so no leg's exit code was ever actually read. It surfaced only because
    # the null happened to compare as non-zero and turned a healthy BASE build FAIL.
    # Had it defaulted the other way it would have been a silent green - fault #1's
    # detector reporting nothing while comparing nothing, which is the exact species
    # readme.md's "wrong side of the coin" section is about.
    # So the detector now has its own injection: kill the process mid-run and require
    # the wrapper to name the exit code.
