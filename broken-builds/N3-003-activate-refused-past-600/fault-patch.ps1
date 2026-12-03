    @{ name    = 'N3-003-activate-refused-past-600'
       cluster = 'N3-003 Activation flag - the refused-activation half: past f=600 CUnit::Activate returns without setting the flag, so the late Gaia jammer is never active (neither at its creation nor after the scripted ONOFF on) and its upkeep never drains'
       collector = 'the ''act <unit> <0|1>'' line per unit in every ''#B S'' block (Spring.GetUnitIsActive, chk3_oracle.lua projectSynced) and the Gaia ''t 12'' resource line, compared per-leg against the embedded baseline and across legs'
       file    = 'rts\Sim\Units\Unit.cpp'
       # CUnit::Activate (Unit.cpp:2385) is the only writer of `activated = true` (:2391); its callers are
       # FinishedBuilding for activateWhenBuilt defs (:431), the ONOFF command (CommandAI.cpp:895-899), the
       # unit-script ACTIVATION value and the air move types. The build refuses every activation past f=600.
       # Checker additions (chk3_oracle.lua, 7 Sep 2026): the 'act' line moved from the SD block to every S
       # block; a Gaia armjamt (activatewhenbuilt = true, onoffable = true, energyupkeep = 40) created at
       # f=4560 in the late corner content ('late-jammer'), CMD.ONOFF off at f=4620 and on at f=4680. The
       # earlier attempt (N3-003-activate-skipped-odd-ids, FAILED-ATTEMPT.md) measured that nothing activates
       # after f=600 on the stock content, which this content supplies.
       find    = '	if (activated)' + [char]10 + '		return;' + [char]10 + '' + [char]10 + '	activated = true;'
       repl    = '	if (activated || gs->frameNum > 600)' + [char]10 + '		return;' + [char]10 + '' + [char]10 + '	activated = true;'
       # MEASURED 7 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260907-060128-quick
       # vs control runs-v3/20260907-054416-check (the 7 Sep 2026 baseline): the late jammer (unit 14338, armjamt,
       # Gaia, created at f=12960) reads 'act 14338 0' at S 12960, 13080, 13140 and 13200 where the control reads
       # 1 (S 13020 reads 0 in both - the scripted ONOFF off); the Gaia 't 12' line at S 13020 keeps energy
       # 100000.0 with expense 0.0 where the control shows 99920.0 and expense 40.0 (the upkeep the flag gates).
       # Downstream of the flag the late-corner records move too: from EV 13080 on, 35 FeatureDestroyed and 7
       # FeatureCreated lines differ, S 13080 and S 13200 carry 50 differing 'f' lines each (the map trees at
       # the late corner, ids 396 / 518 among the first) plus 'fori' 50, 'wpn' 40, 'w' 8 and 'pc' 364 lines, and
       # the id 33 checksum moves (4 net lines) - the sequence of synced writes differs from f=12960 on; cause of
       # the feature difference not established beyond the flag. Wrapper "QUICK (incomplete): FAIL - block
       # 'chk_results_ui|#B EV 13080' differs [15 differ, 0 missing, 0 extra of 1661; by stream: chk_results=11
       # chk_results_ui=3 net=1] kinds: chk_results[pc=364 f=300 fori=50 wpn=40 t=16 act=8 w=8]
       # chk_results_ui[pc=180 FeatureCreated=2 FeatureDestroyed=2] net[SYNCRESPONSE=4]", exit 1. A first
       # launch of the same binary (runs-v3/20260907-054807-quick) never started - the copied executable was
       # unreadable at process start; the rerun above is the measurement.
       # RE-MEASURED 7 Sep 2026 on the 4800-frame timeline (END 13200 -> 4800, the late window moved to f=4560): runs-v3/20260907-190206-quick vs control runs-v3/20260907-185930-check: first divergent '#B EV 1020', 200 of 766 blocks (chk_results=161 chk_results_ui=33 dump1320-1323=5 net=1), the late jammer now at f=4560 with its off/on at 4620/4680; every declared kind moved; wall 76.1 s.
       expectedKinds = @('act', 't', 'f', 'fori', 'pc', 'wpn', 'w', 'FeatureCreated', 'FeatureDestroyed', 'SYNCRESPONSE')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'the late jammer never activates: ''act 14338 0'' from S 12960 on where the control reads 1, the Gaia energy line stops draining, and the late-corner features, pieces, weapons and id 33 move with it' },
