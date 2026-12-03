    @{ name    = 'N2-011-unitdef-ids-reversed'
       cluster = 'N2-011 Content identity - numeric definition ids assigned in a different order, so the same content runs under different ids'
       collector = 'the S/U ''u'' lines (unitDefID column for every unit), the L ''ids'' sample (GetUnitDefID) and the L ''seldefs''/''seltally'' tallies keyed by def id, compared by the wrapper against the embedded baseline'
       file    = 'rts\Sim\Units\UnitDefHandler.cpp'
       # CUnitDefHandler::Init assigns ids in the order of the UnitDefs table keys (UnitDefHandler.cpp:31,
       # PushNewUnitDef :64 defID = vector size). Reversing the iteration order gives every def a
       # different id while the content is unchanged. Load-time, so guard-free.
       find    = '		const string& unitName = unitDefNames[a];'
       repl    = '		const string& unitName = unitDefNames[unitDefNames.size() - 1 - a];'
       # MEASURED 5 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260905-124639-quick
       # vs control runs-v3/20260905-104634-check: '#B S 0' differs in 12 lines (the 12 commanders),
       # e.g. 'u 6800 52 0 0 1500 ...' -> 'u 6800 548 0 0 1500 ...' (def id column, position unchanged),
       # '#B L 0': 'ids 6800 0 52 nil' -> 'ids 6800 0 548 nil'; 1102 of 1654 blocks differ, 0 missing;
       # kinds u=178368 seldefs=412 seltally=412 grp=112. Wrapper "QUICK (incomplete): FAIL - block
       # 'chk_results_ui|#B EV 0' differs", exit 1.
       expectedKinds = @('u', 'seldefs', 'seltally')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'definition ids reassigned: the def-id column of every u line and the def-keyed selection tallies move from frame 0' },
