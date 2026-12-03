    @{ name    = 'N2-032-recent-damage-decay-doubled'
       cluster = 'N2-032 Recent-damage history - the recent-damage value decays faster, so the severity handed to Killed() and the corpse type it selects change'
       collector = 'the S/U ''f'' lines (feature def id per feature: the wreck or heap the death script chose) compared by the wrapper against the embedded baseline'
       file    = 'rts\Sim\Units\Unit.cpp'
       # CUnit::SlowUpdate decays recentDamage by 0.9 per slow update (Unit.cpp:678); CCobInstance::Killed
       # passes recentDamage / maxHealth * 100 as severity (CobInstance.cpp:229) and BAR's COB scripts
       # branch on it (scripts/Units/armpw.bos:1607-1619: severity <= 25 corpsetype 1, <= 50 corpsetype 2).
       # Past f=600 the decay is 0.5, so deaths report a lower severity and different corpses appear.
       find    = '	recentDamage *= 0.9f;'
       repl    = '	recentDamage *= ((gs->frameNum > 600) ? 0.5f : 0.9f);'
       # MEASURED 5 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260905-131015-quick
       # vs control runs-v3/20260905-104634-check: S 600 identical; '#B S 660' 230 ctl-only / 234
       # run-only f lines, e.g. feature 535 'f 535 290 2684 ... 32 ...' -> 'f 535 291 7782.04 ... 13 ...'
       # (a different corpse def at a different death); 1040 of 1654 blocks differ, 0 missing; kinds
       # f=1652998 u=102012. Wrapper "QUICK (incomplete): FAIL - block 'chk_results_ui|#B EV 660'
       # differs", exit 1.
       expectedKinds = @('f', 'u')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'recent-damage decay doubled past f=600: the death scripts choose different corpses, f lines move from S 660' },
