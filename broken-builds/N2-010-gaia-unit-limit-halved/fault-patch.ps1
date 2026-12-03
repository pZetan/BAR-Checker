    @{ name    = 'N2-010-gaia-unit-limit-halved'
       cluster = 'N2-010 Per-team unit limits and allocation ceilings - per-team quota arithmetic wrong (the Gaia share of MAX_UNITS), read back in the t record and then fatal to the unit handler'
       collector = 'the S/U ''t'' lines (Spring.GetTeamMaxUnits per team at every checkpoint) compared by the wrapper against the embedded baseline, then the wrapper''s exit-code arm (FAIL-EXIT) and stream-completeness arm'
       file    = 'rts\Sim\Misc\TeamHandler.cpp'
       # CTeamHandler::LoadFromSetup gives Gaia the remainder MAX_UNITS - teams * per-team limit
       # (TeamHandler.cpp:75); the unit handler's global limit is the sum of all team limits
       # (UnitHandler.cpp CalcMaxUnits). Halving Gaia's share makes the readback wrong from frame 0
       # and the sum inconsistent with the id pool. Load-time, so guard-free.
       find    = '		gaia.SetMaxUnits(MAX_UNITS - ((teams.size() - 1) * teams[0].GetMaxUnits()));'
       repl    = '		gaia.SetMaxUnits((MAX_UNITS - ((teams.size() - 1) * teams[0].GetMaxUnits())) / 2);'
       # MEASURED 5 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260905-124518-quick
       # vs control runs-v3/20260905-104634-check: '#B S 0' differs in exactly one line, the Gaia team
       # record 't 12 100000 0 0 100000 0 0 0 8000 0' -> '... 0 6766 0' (max-units column); then 26
       # LuaRules callin errors at f=30 (BAR gadgets reading nil for units the shrunken handler cannot
       # hold) and '[f=0000030] Exception: Access violation' in GroundMoveSystem::Update <-
       # CUnitHandler::Update <- CGame::SimFrame; stream ends at '#B SYNCB 0' + '#B SHUTDOWN 0'
       # (8 of 843 blocks); '[h1] FAIL-EXIT(-1003)', 'QUICK RESULT: FAIL-EXIT(-1003)', exit 1.
       # No expectedKinds: a FAIL-EXIT verdict carries no 'kinds:' part (as PROCDEATH-nonzero-exit).
       sigName = 'Gaia quota arithmetic wrong: t 12 max-units 8000 -> 6766 at S 0, then the unit handler dies at f=30 (FAIL-EXIT)' },
