    @{ name    = 'N2-004-getunitposition-two-values'
       cluster = 'N2-004 Public Lua API return contract - a binding returns a different value count (GetUnitPosition drops its third return)'
       collector = 'the S/U ''u'' lines (the z column of every unit, written from the third return of Spring.GetUnitPosition) compared by the wrapper against the embedded baseline'
       file    = 'rts\Lua\LuaSyncedRead.cpp'
       # LuaSyncedRead::GetUnitPosition returns three numbers (GetSolidObjectPosition). Past f=600 it
       # pops the third, returning two. The oracle's g() prints a missing value as 0, so every u line's
       # z column reads 0 and stock content that unpacks three values sees nil. gs resolves here.
       find    = '	return (GetSolidObjectPosition(L, ParseUnit(L, __func__, 1), false));'
       repl    = '	{ const int chkN = GetSolidObjectPosition(L, ParseUnit(L, __func__, 1), false); if (gs->frameNum > 600 && chkN == 3) { lua_pop(L, 1); return 2; } return chkN; }'
       # MEASURED 5 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260905-132241-quick
       # vs control runs-v3/20260905-104634-check: S 600 identical; '#B S 660' 541 ctl-only / 540
       # run-only u lines, every one with the z column 0, e.g. 'u 117 443 1 1 7121.266 52.875
       # 2652.097 ...' -> 'u 117 443 1 1 7121.266 52.875 0.000000000 ...'; 1220 of 1654 blocks
       # differ, 0 missing; kinds u=158880 pc=209524. Wrapper "QUICK (incomplete): FAIL - block
       # 'chk_results_ui|#B EV 660' differs", exit 1.
       expectedKinds = @('u', 'pc')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'GetUnitPosition returns two values past f=600: the z column of every u line reads 0 from S 660' },
