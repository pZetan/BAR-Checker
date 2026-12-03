    @{ name    = 'N2-021-repair-step-halved'
       cluster = 'N2-021 Unit health recovery - the repair half: a builder restores half the health per build step'
       collector = 'the S/U ''u'' lines'' health column (Spring.GetUnitHealth for every unit at every checkpoint) compared by the wrapper against the embedded baseline'
       file    = 'rts\Sim\Units\Unit.cpp'
       # CUnit::AddBuildPower's repair branch (Unit.cpp:1987, 'else if (health < maxHealth)') computes
       # step = min(amount / buildTime, 1 - health/maxHealth) and adds maxHealth * step. Past f=600 the
       # step is halved. BAR's builders repair damaged units around them during the battle.
       find    = '			const float step = std::min(amount / buildTime, 1.0f - (health / maxHealth));'
       repl    = '			const float step = std::min(amount / buildTime, 1.0f - (health / maxHealth)) * ((gs->frameNum > 600) ? 0.5f : 1.0f);'
       # MEASURED 5 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260905-221525-quick
       # vs control runs-v3/20260905-104634-check: S 600 and 660 identical; first divergent '#B S 720'
       # with 122 ctl-only / 122 run-only u lines, e.g. unit 117 health 2018.558105469 -> 2018.558349609
       # and unit 796 169.657180786 -> 169.677780151 (positions identical: a repaired unit's health
       # lands elsewhere); 1033 of 1654 blocks differ, 0 missing; kinds u=91720 pc=130974. Wrapper
       # "QUICK (incomplete): FAIL - block 'chk_results_ui|#B EV 720' differs", exit 1.
       expectedKinds = @('u', 'pc')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'repair step halved past f=600: repaired units'' health columns move from S 720' },
