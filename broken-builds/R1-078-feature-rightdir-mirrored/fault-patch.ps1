    @{ name    = 'R1-078-feature-rightdir-mirrored'
       cluster = 'R1-078 Instrumented fields at every checkpoint - the feature half: past f=600 every feature whose transform is (re)built gets its rightdir negated, so wrecks created from then on carry a mirrored local frame'
       collector = 'the ''fori'' record in every ''#B S <f>'' block with f a multiple of 600 (chk3_oracle.lua projectSynced): the transform''s front, X and up columns and midPos/aimPos of every feature, raw, compared per-leg against the embedded baseline; the two dump frames'' xdir lines move for the features alive then'
       file    = 'rts\Sim\Features\Feature.cpp'
       # CFeature::UpdateTransformAndPhysState (Feature.cpp:528) rebuilds a feature's direction vectors
       # and transform at creation (Initialize, :233) and whenever it moves. Past f=600 the build negates
       # rightdir right after UpdateDirVectors, so every feature created or moved from then on has a
       # mirrored X axis while its position, heading, health and resources stay as they were. gs resolves
       # in this TU. Checker addition (chk3_oracle.lua): the 'fori' line per feature at every S checkpoint
       # that is a multiple of 600 (every tenth checkpoint - the map holds 5,000-12,500 live features per
       # checkpoint, 2.77 million 'f' lines in the baseline stream, so a line per feature per checkpoint
       # would double the 306 MB stream).
       find    = '	UpdateDirVectors(!def->upright && IsOnGround(), true, 0.0f);' + [char]10 + '	UpdateTransform(pos, true);'
       repl    = '	UpdateDirVectors(!def->upright && IsOnGround(), true, 0.0f); if (gs->frameNum > 600) { rightdir.x = -rightdir.x; rightdir.y = -rightdir.y; rightdir.z = -rightdir.z; }' + [char]10 + '	UpdateTransform(pos, true);'
       # MEASURED 6 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260906-170532-quick
       # vs control runs-v3/20260906-165244-check: the mirrored frame also mirrors the wreck's collision
       # volume, so the game diverges from the first checkpoint past the guard - S 660 first differs in unit
       # health values ('u 176 ... 301.473999023 ...' -> '... 301.515441895 ...'), EV 660 gains 'UnitDestroyed
       # 12475 469 1 nil nil nil' and 'FeatureCreated 8939 1' - and 1043 of 1660 blocks differ (measure.py:
       # PERLEG=197 S=210 SD=53 U=210 UD=53; EV=42 EVNET=4 L=210 LD=53; both dumps). The 'fori' record moves
       # directly: at S 1200, 2139 'fori' lines differ (the S 600 sample is identical, 0 lines), including
       # ids the diverged game recycled (feature 5 is the map feature at midPos 2658.04 -45.58 1342.03 in the
       # control and a wreck at 2626.43 -69.35 2641.60 in the build); the dumps' 'xdir' lines move (17,977
       # at 855, 23,154 at 1320). Wrapper "QUICK (incomplete): FAIL - block 'chk_results_ui|#B EV 660' differs
       # [1043 differ, 0 missing, 0 extra of 1660; by stream: chk_results=723 chk_results_ui=309
       # dump1320-1323=5 dump855-858=5 net=1] kinds: chk_results[f=1656794 pc=139640 u=100146 fori=93682
       # ori=40705 wpn=32422 ...] ... net[SYNCRESPONSE=4]", exit 1. The isolated feature-field case is
       # R1-078-feature-aimpos-raised.
       expectedKinds = @('f', 'pc', 'u', 'fori', 'ori', 'wpn', 'p', 'mt', 'rp', 't', 'cmd', 'w', 'q', 'selids', 'seldefs', 'seltally', 'sel', 'act', 'los', 'ulife', 'FeatureCreated', 'FeatureDestroyed', 'selsorted', 'selcount', 'UnitCommand/64', 'ids', 'UnitCmdDone', 'UnitDestroyed', 'UnitDamaged/64', 'UnitSeismicPing', 'grp', 'UnitEnteredLos', 'UnitIdle', 'UnitLeftLos', 'UnitLeftWater', 'UnitEnteredRadar', 'UnitLeftRadar', 'UnitEnteredWater', 'GroupChanged', 'UnitEnteredAir', 'UnitLeftAir', 'xdir', 'midPos', 'zdir', 'absWeaponPos', 'oldSlowUpPos', 'oldUpdatePos', 'heading', 'relAimPos', 'relMidPos', 'ydir', 'relWeaponMuzzlePos', 'relAimFromPos', 'physicalState', 'visible', 'SleepingThreads', 'centerNormals', 'faceNormals', 'genState', 'heightmap', 'smoothMesh', 'orderTarget->id', 'WaitingThreads', 'SYNCRESPONSE')   # record kinds this build must move, copied from the FAIL line's kinds: part   # 1 Oct 2026 (ruling 37): umf trimmed - unmoved today, side effects of 8 Sep (restored_cause.txt); the case's own record moves (logs/reprove)
       sigName = 'features created past f=600 carry a negated rightdir: their ''fori'' X column flips sign at every sampled checkpoint from S 1200 on' },
