    @{ name    = 'N2-002-slowupdate-after-unit-update'
       cluster = 'N2-002 Synced consumers observing mid-phase state - two sim phases reordered, so slow updates read post-move state instead of pre-move state'
       collector = 'the S/U ''u'' lines (health, position, heading) and the ''los'' grid, compared by the wrapper against the embedded baseline'
       file    = 'rts\Sim\Units\UnitHandler.cpp'
       # CUnitHandler::Update (UnitHandler.cpp:442) runs SlowUpdateUnits before UpdateUnits. Past
       # f=600 the order is swapped, so every slow update (LOS, autoheal, weapon slow update) reads
       # the state after this frame's unit updates instead of before them. gs resolves in this TU.
       find    = '	SlowUpdateUnits();' + [char]10 + '	UpdateUnits();'
       repl    = '	if (gs->frameNum > 600) { UpdateUnits(); SlowUpdateUnits(); } else { SlowUpdateUnits(); UpdateUnits(); }'
       # MEASURED 5 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260905-133526-quick
       # vs control runs-v3/20260905-104634-check: S 600 identical; '#B S 660' 95 ctl-only / 94 run-only
       # u lines (e.g. unit 176 health 301.473999023 -> 310.406860352, unit 207 position and heading);
       # 1041 of 1654 blocks differ, 0 missing; kinds u=100962 pc=138622 wpn=32480. Wrapper "QUICK
       # (incomplete): FAIL - block 'chk_results_ui|#B EV 660' differs", exit 1.
       expectedKinds = @('u', 'pc', 'wpn')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'slow updates run after unit updates past f=600: u health/position lines move from S 660' },
