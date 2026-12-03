    @{ name    = 'E3-intercepted-flag-flip'
       cluster = 'E3 - the projectile interception flag is reported wrongly'
       collector = 'S stream p record, field 11 - GetProjectileIsIntercepted over ALL projectiles'
       file    = 'rts\Lua\LuaSyncedRead.cpp'
       # MEASURED FIRST, and it is why this case exists: the field reads 0 in 66,286
       # samples across 60 runs and all four baseline legs. A cited collector that has
       # never held anything but one value had never been shown to detect anything -
       # the unitsToBeRemoved and GetAIInfo species, third instance. GATE 3 could not
       # report it because it keys by record LABEL and the p record moves for other
       # reasons; see P4-26.
       # ONE-SIDED, and said out loud: this proves the harness catches a candidate that
       # reports interception where base reports none. It cannot prove the reverse,
       # because base already reads 0 everywhere.
       find    = '	lua_pushboolean(L, wpro->IsBeingIntercepted());'
       repl    = '	lua_pushboolean(L, wpro->IsBeingIntercepted() || (gs->frameNum > 600));'
       sig     = { param($ctl, $run)
                   ((Count-Intercepted $run) -gt 0) -and ((Count-Intercepted $ctl) -eq 0) }
       expectedKinds = @('p')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'the p record intercepted field became non-zero, which it has never been in any retained run' },

