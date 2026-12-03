    @{ name    = 'N2-001-slowupdate-slice-widened'
       cluster = 'N2-001 Update cadence of unit, weapon and subsystem slow updates - the slow-update slice advances faster, so every unit is slow-updated on different frames'
       collector = 'the S/U ''u'' lines (health via autoheal, LOS-driven fields), the SD ''wpn'' lines and the ''los'' grid, compared by the wrapper against the embedded baseline; the retained D8-halve-unitidle carries the idle-transition delivery half'
       file    = 'rts\Sim\Units\UnitHandler.cpp'
       # CUnitHandler::SlowUpdateUnits staggers CUnit::SlowUpdate (Unit.cpp:978, autoheal, LOS,
       # cloak) and CUnit::SlowUpdateWeapons (Weapon.cpp:780) over UNIT_SLOWUPDATE_RATE frames by
       # advancing a slice of logicalCnt units per frame. Past f=600 the slice is one unit wider,
       # so the frame on which each unit's slow update lands shifts. gs resolves in this TU.
       find    = '	const size_t logicalCnt = (activeUnits.size() / UNIT_SLOWUPDATE_RATE) + 1;'
       repl    = '	const size_t logicalCnt = (activeUnits.size() / UNIT_SLOWUPDATE_RATE) + ((gs->frameNum > 600) ? 2 : 1);'
       # MEASURED 5 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260905-124241-quick
       # vs control runs-v3/20260905-104634-check: S 600 identical; first divergent '#B S 660' with
       # 110 ctl-only / 110 run-only u lines, e.g. unit 176 (armpw) health 301.473999023 -> 300.125732422
       # (a different autoheal frame) and unit 117 position 7121.266 -> 7120.396; 1095 of 1654 blocks
       # differ, 0 missing; kinds u=103730 pc=142554 wpn=32944. Wrapper "QUICK (incomplete): FAIL -
       # block 'chk_results_ui|#B EV 660' differs", exit 1.
       expectedKinds = @('u', 'pc', 'wpn')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'slow-update cadence shifted past f=600: u health/position and wpn lines move from S 660' },
