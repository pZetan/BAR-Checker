    @{ name    = 'N2-021-autoheal-halved'
       cluster = 'N2-021 Unit health recovery - the autoheal half: a unit restores half the health per slow update'
       collector = 'the S/U ''u'' lines'' health column (Spring.GetUnitHealth for every unit at every checkpoint), compared by the wrapper against the embedded baseline; the repair half is the sibling build N2-021-repair-step-halved'
       file    = 'rts\Sim\Units\Unit.cpp'
       # CUnit::SlowUpdate adds unitDef->autoHeal per slow update while health < maxHealth
       # (Unit.cpp:1098-1100); BAR defs carry autoheal 1..10 on most units. Past f=600 the amount is
       # halved. Damaged survivors of the continuous combat supply the trigger. gs resolves in this TU.
       find    = '		health += unitDef->autoHeal;'
       repl    = '		health += unitDef->autoHeal * ((gs->frameNum > 600) ? 0.5f : 1.0f);'
       # MEASURED 5 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260905-130246-quick
       # vs control runs-v3/20260905-104634-check: S 600 identical; '#B S 660' exactly 4 ctl-only / 4
       # run-only lines, all health: 'u 6424 431 ... 94.000000000 ...' -> '... 89.000000000 ...'
       # (units 6424, 6890, 15245 and one more, positions unchanged); 1036 of 1654 blocks differ, 0
       # missing; kinds u=87664 (health first, the rest follows from different survival). Wrapper
       # "QUICK (incomplete): FAIL - block 'chk_results_ui|#B L 660' differs", exit 1.
       expectedKinds = @('u', 'pc')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'autoheal halved past f=600: the health column of damaged idle units moves at S 660 (94 -> 89), nothing else in those lines' },
