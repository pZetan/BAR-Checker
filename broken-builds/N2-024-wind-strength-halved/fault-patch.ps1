    @{ name    = 'N2-024-wind-strength-halved'
       cluster = 'N2-024 Wind and tidal state - the wind strength the engine exposes is wrong'
       collector = 'the S/U ''w'' line (Spring.GetWind x, z, strength and Spring.GetTidal at every checkpoint; the fifth column is the game-over flag) compared by the wrapper against the embedded baseline'
       file    = 'rts\Sim\Misc\Wind.cpp'
       # EnvResourceHandler::Update (Wind.cpp:93) blends the wind vector every frame and clamps its
       # strength (Wind.cpp curWindStrength line). Past f=600 the clamped strength is halved, so the
       # wind vector and strength the generators and Spring.GetWind see are wrong. gs resolves here.
       find    = '	curWindStrength = std::clamp(curWindVec.LengthNormalize(), minWindStrength, maxWindStrength);'
       repl    = '	curWindStrength = std::clamp(curWindVec.LengthNormalize(), minWindStrength, maxWindStrength) * ((gs->frameNum > 600) ? 0.5f : 1.0f);'
       # MEASURED 5 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260905-130515-quick
       # vs control runs-v3/20260905-104634-check: only the w line moves - '#B S 660' 'w 6.211951256
       # 0.976835668 6.288286209 21.000000000 0' -> 'w 3.105975628 0.488417834 3.144143105 21.000000000 0'
       # (x, z and strength halved, tidal 21 unchanged); 420 of 1654 blocks differ (every S and U block
       # from 660 on), 0 missing; kinds w=840 and nothing else; UI file identical. Wrapper "QUICK
       # (incomplete): FAIL - block 'chk_results|#B S 660' differs", exit 1.
       expectedKinds = @('w')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'wind strength halved past f=600: the w line moves at every S/U checkpoint from 660, no other kind moves' },
