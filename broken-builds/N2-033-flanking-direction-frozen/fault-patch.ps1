    @{ name    = 'N2-033-flanking-direction-frozen'
       cluster = 'N2-033 Flanking bonus - the protection direction stops swinging toward attacks, so the directional damage multiplier differs'
       collector = 'the S/U ''u'' lines'' health column (damage applied per hit) compared by the wrapper against the embedded baseline'
       file    = 'rts\Sim\Units\Unit.cpp'
       # CUnit::GetFlankingDamageBonus mode 1 (Unit.cpp:1185-1191) swings flankingBonusDir toward the
       # attack direction by the accumulated mobility, then computes the multiplier. BAR enables mode 1
       # by default (gamedata/modrules.lua:47 flankingBonus.defaultMode = 1; UnitDef.cpp:468 reads it).
       # Past f=600 the swing is skipped, so the multiplier and the damage differ.
       find    = '		flankingBonusDir += (attackDir * flankingBonusMobility);'
       repl    = '		if (gs->frameNum <= 600) flankingBonusDir += (attackDir * flankingBonusMobility);'
       # MEASURED 5 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260905-131245-quick
       # vs control runs-v3/20260905-104634-check: S 600 identical; '#B S 660' 127 ctl-only / 122
       # run-only u lines, e.g. unit 176 health 301.473999023 -> 319.939636230 and unit 207
       # -0.441337824 -> -62.232398987 with positions unchanged; 1042 of 1654 blocks differ, 0 missing;
       # kinds u=109214 pc=158400. Wrapper "QUICK (incomplete): FAIL - block 'chk_results_ui|#B EV 660'
       # differs", exit 1.
       expectedKinds = @('u', 'pc')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'flanking direction frozen past f=600: damage multipliers change, u health columns move from S 660' },
