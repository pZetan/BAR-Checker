    @{ name    = 'N2-020-ground-turn-step-halved'
       cluster = 'N2-020 Per-frame movement state - the ground move type applies half the heading step, so heading, direction and position diverge'
       collector = 'the S/U ''u'' lines (position, velocity, heading columns) and the SD ''mt'' waypoint lines, compared by the wrapper against the embedded baseline'
       file    = 'rts\Sim\MoveTypes\GroundMoveType.cpp'
       # CGroundMoveType::ChangeHeading (GroundMoveType.cpp:1424) applies the path controller's
       # delta heading through owner->AddHeading. Past f=600 the applied step is halved: units turn
       # slower, their heading, front direction and hence position diverge. gs resolves in this TU.
       find    = '	owner->AddHeading(rawDeltaHeading, !owner->upright && owner->IsOnGround(), owner->IsInAir(), owner->unitDef->upDirSmoothing);'
       repl    = '	owner->AddHeading((gs->frameNum > 600) ? (rawDeltaHeading / 2) : rawDeltaHeading, !owner->upright && owner->IsOnGround(), owner->IsInAir(), owner->unitDef->upDirSmoothing);'
       # MEASURED 5 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260905-130017-quick
       # vs control runs-v3/20260905-104634-check: S 600 identical; '#B S 660' 175 ctl-only / 174
       # run-only u lines, e.g. unit 117 heading 26832 -> 27058 with position 7121.266 -> 7122.087 and
       # velocity 0.655 -> 0.633; 1180 of 1654 blocks differ, 0 missing; kinds u=115792 pc=149130
       # wpn=33034. Wrapper "QUICK (incomplete): FAIL - block 'chk_results_ui|#B EV 660' differs", exit 1.
       expectedKinds = @('u', 'pc', 'wpn')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'heading step halved past f=600: u heading, velocity and position columns move from S 660' },
