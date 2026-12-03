    @{ name    = 'A7C5-resurrect-progress-frozen'
       cluster = 'A7 / C5 - wreck reclaim + resurrect; a resurrection in progress never advances'
       collector = "S-stream f records (the target wreck persists; reclaimLeft now recorded, chk3_oracle.lua:206) and u records / EV UnitCreated-UnitFinished deliveries (the resurrected unit never appears)"
       file    = 'rts\Sim\Units\UnitTypes\Builder.cpp'
       find    = "		curResurrectee->resurrectProgress += step;"
       repl    = "		if (gs->frameNum <= 600) curResurrectee->resurrectProgress += step;"
       # CBuilder::UpdateResurrect (Builder.cpp:423): the step is computed and the
       # resources charged, but past f=600 the progress no longer accumulates.
       # Content (restored + corrected 2 Sep 2026): at f=450 the four 'rez' bots
       # (armrectr/cornecro, canresurrect) are PLACED at x 3540, z 1444..1516 and
       # resurrect the nearest real wreck - the f=150 burst corpse 855 at (3456,1492)
       # - which completes ~f=700 in the baseline. Drowned units cannot walk
       # (maxwaterdepth 22 at y about -85), hence placement.
       # BUILD NOTE: build-one.ps1's restore failed ('user-mapped section open');
       # the source was restored from this .orig by hand AND re-touched (21:23:54),
       # verified byte-identical, before any later build.
       # MEASURED 2 Sep 2026: exit 1, 830 of 1653 blocks, first divergent block
       # '#B S 720' / '#B EV 720' (S 0..S 660 identical); corpse 855 persists through
       # S 13200 against control S 660; the control's resurrected team-0 armpw 31234
       # at (3456,1492) from S 720 on never appears; the A7 reclaim row drains
       # identically (20/6/1 corpses at S 480/600/660) - the fault is resurrect-only;
       # all ph lines ok.
       # (control baseline-v3 of runs-v3/20260902-203636-check vs broken runs-v3/20260902-212355-quick)
       expectedKinds = @('f', 'pc', 'u', 'wpn', 'mt', 'p', 't', 'w', 'rp', 'cmd', 'q', 'ulife', 'sel', 'FeatureCreated', 'ids', 'FeatureDestroyed', 'selsorted', 'UnitCommand/64', 'UnitDestroyed', 'UnitEnteredRadar', 'UnitEnteredLos', 'UnitCmdDone', 'UnitCreated', 'UnitFinished', 'UnitIdle', 'UnitEnteredWater', 'UnitSeismicPing', 'UnitDamaged/64', 'grp', 'UnitLeftRadar', 'UnitEnteredAir', 'UnitLeftLos', 'selcount', 'UnitFromFactory', 'midPos', 'absWeaponPos', 'xdir', 'zdir', 'oldSlowUpPos', 'oldUpdatePos', 'heading', 'ydir', 'relWeaponMuzzlePos', 'relAimFromPos', 'relAimPos', 'relMidPos', 'visible', 'physicalState', 'SleepingThreads', 'centerNormals', 'faceNormals', 'genState', 'heightmap', 'smoothMesh', 'orderTarget->id', 'WaitingThreads', 'SYNCRESPONSE')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)   # 1 Oct 2026 (ruling 37): GroupChanged trimmed - unmoved today, side effects of 8 Sep (restored_cause.txt); the case's own record moves (logs/reprove)
       sigName = 'the wreck never becomes a unit; f record persists, u record absent' },
