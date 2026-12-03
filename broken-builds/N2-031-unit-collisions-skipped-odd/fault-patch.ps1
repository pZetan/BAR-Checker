    @{ name    = 'N2-031-unit-collisions-skipped-odd'
       cluster = 'N2-031 Collision response - unit-unit collision handling skipped for half the colliders, so units overlap and displace differently; the unit-feature half is the sibling build N2-031-feature-collisions-skipped-odd'
       collector = 'the S/U ''u'' lines (position, velocity, heading) compared by the wrapper against the embedded baseline'
       file    = 'rts\Sim\MoveTypes\GroundMoveType.cpp'
       # CGroundMoveType::HandleUnitCollisions (GroundMoveType.cpp:2781) is the unit-unit response
       # called from HandleObjectCollisions (:2535). Past f=600 it returns at once for odd-id colliders,
       # so those units push through others and are pushed differently. gs resolves in this TU.
       find    = '	const bool allowUCO = modInfo.allowUnitCollisionOverlap;'
       repl    = '	if (gs->frameNum > 600 && (collider->id & 1)) return; const bool allowUCO = modInfo.allowUnitCollisionOverlap;'
       # MEASURED 5 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260905-130746-quick
       # vs control runs-v3/20260905-104634-check: S 600 identical; '#B S 660' 147 ctl-only / 146
       # run-only u lines, e.g. unit 176 (id even, pushed by odd neighbours that no longer respond)
       # 7460.158/2442.097 -> 7505.965/2517.775 and unit 117 velocity 0.655 -> 1.096; 1040 of 1654
       # blocks differ, 0 missing; kinds u=106414 pc=148936. Wrapper "QUICK (incomplete): FAIL - block
       # 'chk_results_ui|#B EV 660' differs", exit 1.
       expectedKinds = @('u', 'pc')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'unit-unit collision response skipped for odd ids past f=600: positions and velocities move from S 660' },
