    @{ name    = 'N2-012-air-goal-speed-halved'
       cluster = 'N2-012 Movement classes - a minority class (hover-air, the bombers) left on a different path: its goal speed halved while the ground class is untouched'
       collector = 'the S/U ''u'' lines of the affected class (position, velocity) compared by the wrapper against the embedded baseline; the ground class and movement-failure deliveries are held by the retained W1-stale-waypoint, W1-qtpfs-search-batch-membership and UMF-unitmovefailed-delivery-suppressed'
       file    = 'rts\Sim\MoveTypes\HoverAirMoveType.cpp'
       # CHoverAirMoveType (the bombers' class, 8 per side from the f=30 spawn) sets wantedSpeed
       # toward the goal (HoverAirMoveType.cpp:565). Past f=600 that speed is halved for this class
       # only, so aircraft positions and velocities diverge while ground units do not. gs resolves.
       find    = '		wantedSpeed = (goalVec / goalDist) * std::min(goalSpeed, maxWantedSpeed);'
       repl    = '		wantedSpeed = (goalVec / goalDist) * std::min(goalSpeed, maxWantedSpeed) * ((gs->frameNum > 600) ? 0.5f : 1.0f);'
       # MEASURED 5 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260905-133755-quick
       # vs control runs-v3/20260905-104634-check: S 600 identical; '#B S 660' exactly 10 ctl-only / 10
       # run-only lines, all def 524 (the air units), e.g. 'u 6157 524 12 12 9269.533 291.830 5092.670
       # -1.559 0 0.899 ...' -> '... 9315.569 291.830 5066.166 -0.780 0 0.449 ...' (velocity halved);
       # 852 of 1654 blocks differ, 0 missing; kinds pc=12720 u=9352 cmd=3552. Wrapper "QUICK
       # (incomplete): FAIL - block 'chk_results_ui|#B EV 660' differs", exit 1.
       expectedKinds = @('u', 'pc')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'hover-air goal speed halved past f=600: only the air units'' u lines move at S 660 (10 lines, all def 524)' },
