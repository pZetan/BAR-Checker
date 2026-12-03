    @{ name    = 'O005-halfbuilt-reads-complete'
       cluster = 'O005 - a half-constructed unit reports itself fully built'
       collector = 'S stream u record, build-progress column (the 5th return of GetUnitHealth)'
       file    = 'rts\Lua\LuaSyncedRead.cpp'
       # O005's trigger is "units read while half-constructed", and its collector cites
       # GetUnitIsBeingBuilt and buildProgress - BOTH tagged [ABSENT], because neither
       # name is in the oracle. The QUANTITY is recorded anyway, as the 5th return of
       # Spring.GetUnitHealth, so the citation is wrong and the coverage is real. The
       # injection makes any unit still under construction read back as complete.
       find    = '	lua_pushnumber(L, unit->captureProgress);
	lua_pushnumber(L, unit->buildProgress);
	return 5;'
       repl    = '	lua_pushnumber(L, unit->captureProgress);
	lua_pushnumber(L, (gs->frameNum > 600 && unit->buildProgress < 1.0f) ? 1.0f : unit->buildProgress);
	return 5;'
       sig     = { param($ctl, $run)
                   (Count-BuildProgressDiff $ctl $run) -gt 0 }
       expectedKinds = @('u')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'the build-progress column reports complete for units still building' },

