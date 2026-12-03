    @{ name    = 'N2-030-experience-gain-halved'
       cluster = 'N2-030 experience award - the attacker gains half the experience per damage/kill, which BAR scales into max health and reload'
       collector = 'the S/U ''u'' lines'' health column (BAR modrules XPValues healthScale 2.5 scales maxHealth and health with experience) and the SD ''wpn'' reloadState, compared by the wrapper against the embedded baseline'
       file    = 'rts\Sim\Units\Unit.cpp'
       # CUnit::AddExperience (Unit.cpp:1366 caller in DoDamage) accumulates experience and, with
       # BAR's modrules (healthScale = 2.5, reloadScale = 1.25, gamedata/modrules.lua:6-11), rescales
       # maxHealth/health and reload speed. Past f=600 every award is halved. gs resolves here.
       find    = '	experience += exp;'
       repl    = '	experience += exp * ((gs->frameNum > 600) ? 0.5f : 1.0f);'
       # MEASURED 5 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260905-134025-quick
       # vs control runs-v3/20260905-104634-check: S 600 identical; '#B S 660' 81 ctl-only / 81
       # run-only u lines, e.g. unit 176 health 301.473999023 -> 294.181182861 and unit 752 664.454956055
       # -> 658.484375000 with positions unchanged (the experience-scaled health); 1039 of 1654 blocks
       # differ, 0 missing; kinds u=112234 pc=160138 wpn=35376. Wrapper "QUICK (incomplete): FAIL -
       # block 'chk_results_ui|#B EV 660' differs", exit 1.
       expectedKinds = @('u', 'pc')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'experience awards halved past f=600: experience-scaled health moves in the u lines from S 660' },
