    @{ name    = 'N2-031-feature-collisions-skipped-odd'
       cluster = 'N2-031 Collision response - the unit-feature half: collision and crushing against features skipped for odd-id colliders'
       collector = 'the S/U ''u'' lines (position, velocity) and ''f'' lines (feature position after being pushed or crushed), compared by the wrapper against the embedded baseline'
       file    = 'rts\Sim\MoveTypes\GroundMoveType.cpp'
       # CGroundMoveType::HandleFeatureCollisions (GroundMoveType.cpp:3004) is the unit-feature response
       # (blocking, displacement, crushing) called from HandleObjectCollisions (:2535). Past f=600 it
       # returns at once for odd-id colliders. gs resolves in this TU.
       find    = '	const float3 crushImpulse = owner->speed * owner->mass * Sign(int(!reversing));' + [char]10 + '	MoveTypes::CheckCollisionQuery colliderInfo(collider);'
       repl    = '	const float3 crushImpulse = owner->speed * owner->mass * Sign(int(!reversing));' + [char]10 + '	if (gs->frameNum > 600 && (collider->id & 1)) return; MoveTypes::CheckCollisionQuery colliderInfo(collider);'
       # MEASURED 5 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260905-221801-quick
       # vs control runs-v3/20260905-104634-check: S 600 and 660 identical; first divergent '#B S 720'
       # with exactly 2 ctl-only / 2 run-only lines: unit 11509 (odd id) 'u 11509 19 0 0 3289.004
       # 0 4294.386 -1.849 0 2.362 ...' -> '... 3296.728 0 4286.566 -0.347 0 0.429 ...' and the
       # feature it met, 'f 12308 47 3284.024 2.688 4320.099 ...' -> 'f 12308 47 3284.074 2.656
       # 4319.842 ...'; 1026 of 1654 blocks differ, 0 missing; kinds u=91118 f=1247506. Wrapper
       # "QUICK (incomplete): FAIL - block 'chk_results_ui|#B L 720' differs", exit 1.
       expectedKinds = @('u', 'f')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'unit-feature collision response skipped for odd ids past f=600: one unit and the feature it meets move first at S 720' },
