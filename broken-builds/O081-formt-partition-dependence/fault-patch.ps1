    @{ name    = 'O081-formt-partition-dependence'
       cluster = 'O081 (of the 18) - for_mt_chunk maxThreads became a per-call read'
       collector = 'LEG AGREEMENT - a synced loop whose result depends on worker count'
       file    = 'rts\Sim\MoveTypes\Systems\GroundMoveSystem.cpp'
       # THIRD site, and the two misses are kept in the record because each was a
       # different way of being invisible:
       #   1. ReadMap centerHeightMap - synced and thread-count dependent, but NOTHING the
       #      checker records reads that array.  PASS.
       #   2. ProjectileHandler for_mt_chunk - that loop is the UNSYNCED branch;
       #      'if constexpr (synced)' takes the serial path, so the synced projectiles were
       #      never touched.  PASS.
       # GroundMoveSystem's for_mt IS synced, runs over units every frame, and unit
       # positions are recorded in S, U and L. No frame guard: gs is not in scope here and
       # the guard is not what makes this a valid test.
       find    = '            moveType->SetMtJobId(i);' + [char]10 + '            moveType->UpdateCollisionDetections();'
       repl    = '            moveType->SetMtJobId(i);' + [char]10 + '            if ((unit->id % 11) == 0) unit->pos.x += 0.002f * ThreadPool::GetNumThreads();' + [char]10 + '            moveType->UpdateCollisionDetections();'
       # REBUILT 2 Sep 2026 (land-move baseline): the first build added 0.0001f per
       # thread and became a single-precision no-op on the h1 leg once the armies stood
       # at x 7000-8400 - a float there has a spacing of 0.00098 (0.00049 below 8192),
       # so 0.0001 rounds back to the same value; the old boxes sat at x 1200-2600 where
       # the spacing is 0.00012-0.00024. Measured on the new baseline with that exe:
       # quick (h1 only) PASS 1653 identical; full matrix FAIL, LEGS h1/h4 and h1/h32
       # first differing block '#B L 60' after 6 identical, gui PASS - so the declared
       # leg-agreement signature still held and only the quick-mode sweep was blind.
       # The offset is now 0.002f per thread (above the spacing on every leg); that exe
       # was deleted 3 Sep 2026 at the user's direction; the attempt is recorded in this note.
       # MEASURED 2 Sep 2026 (rebuilt): quick FAIL, 916 of 1653 blocks, first
       # '#B L 60' (chk_results=561 chk_results_ui=344 dumps 5+5 net 1).
       needsFullMatrix = $true
       sigOut  = { param($out)
                  # ONLY A REAL COMPARISON COUNTS. Compare-Legs has four non-null
                  # returns and all four contain 'LEGS h1/h4': a first differing
                  # block, a missing block, 'NO comparable blocks', and 'not
                  # comparable' - the last meaning THE LEG NEVER RAN. The bare
                  # match accepted all four, so a starved leg scored CONFIRMED.
                  ($out -match "LEGS h1/h4: (first differing block|'[^']*' missing)") -or
                  ($out -match "LEGS h1/h32: (first differing block|'[^']*' missing)") }
       # 7 Sep 2026: 'UnitUnloaded' removed from the list (operator-approved). It had moved in every sweep for these
       # faults only because the oracle's transport-load phase could load a bot the f=180 transfer-out phase had handed
       # to team 1 (sideOf[] never updated; fixed the same day: cargo must be on the transport's live team), which
       # changed the single unload line at EV 360 in the fault run. The fault itself never reaches the unload path
       # (Unit.cpp:826 transport-death release / :2756 DetachUnitCore: no LOS read, no unit-script query, COB
       # transports, position-independent). The case's own collector still moves in the 22:35 sweep of 7 Sep 2026.
       expectedKinds = @('f', 'pc', 'u', 'wpn', 'p', 'mt', 'cmd', 'rp', 't', 'w', 'q', 'hm', 'los', 'ulife', 'sel', 'umf', 'FeatureCreated', 'FeatureDestroyed', 'ids', 'selsorted', 'UnitCmdDone', 'UnitDestroyed', 'UnitEnteredLos', 'UnitCommand/64', 'UnitEnteredRadar', 'UnitDamaged/64', 'UnitLeftLos', 'UnitLeftRadar', 'UnitIdle', 'grp', 'UnitSeismicPing', 'UnitCreated', 'UnitFinished', 'UnitEnteredWater', 'UnitEnteredAir', 'UnitLeftAir', 'selcount', 'UnitLeftWater', 'GroupChanged', 'UnitFromFactory', 'midPos', 'xdir', 'zdir', 'ydir', 'absWeaponPos', 'oldSlowUpPos', 'oldUpdatePos', 'heading', 'relWeaponMuzzlePos', 'relAimPos', 'relMidPos', 'relAimFromPos', 'visible', 'physicalState', 'SleepingThreads', 'centerNormals', 'faceNormals', 'genState', 'heightmap', 'smoothMesh', 'orderTarget->id', 'WaitingThreads', 'SYNCRESPONSE')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)   # 1 Oct 2026 (ruling 37): UnitLoaded, UnitStunned trimmed - unmoved today, side effects of 8 Sep (restored_cause.txt); the case's own record moves (logs/reprove)
       sigName = 'legs disagree (partition-dependent synced loop)' },

    # lua-api#4/#5 claim the UNSYNCED half disagrees with the SYNCED half. The signature is
    # therefore two-sided and unique among these injections: the U stream must differ AND
    # the S stream must stay identical. A defect that moved the sim would break the second
    # half and be rejected.
