    @{ name    = 'gamepipeline45-midframe-live-read'
       cluster = 'game-pipeline#4 / game-pipeline#5 / lua-journal#8 (three of the 18) - budgeted drain, mid-frame live-read grants'
       collector = 'UNSYNC vs SYNC *and* LEG AGREEMENT - an intra-frame snapshot no checkpoint can equal'
       file    = 'rts\Lua\LuaSyncedRead.cpp'
       # The finding's chain is that the unsynced reader sees 'whatever the worker has
       # reached at that wall-clock moment', which is worker-count dependent - so it must
       # break BOTH the unsynced/synced agreement AND leg agreement. Both are required.
       find    = '	const UnitDef* ud = unit->unitDef;'
       repl    = '	if (gs->frameNum > 600 && !CLuaHandle::GetHandleSynced(L)) {' + [char]10 + '		lua_pushnumber(L, unit->health + 0.03125f * ThreadPool::GetNumThreads());' + [char]10 + '		lua_pushnumber(L, unit->maxHealth); lua_pushnumber(L, unit->paralyzeDamage);' + [char]10 + '		lua_pushnumber(L, unit->captureProgress); lua_pushnumber(L, unit->buildProgress); return 5;' + [char]10 + '	}' + [char]10 + '	const UnitDef* ud = unit->unitDef;'
       needsFullMatrix = $true
       sigOut  = { param($out)
                  # ONLY A REAL COMPARISON COUNTS. Compare-Legs has four non-null
                  # returns and all four contain 'LEGS h1/h4': a first differing
                  # block, a missing block, 'NO comparable blocks', and 'not
                  # comparable' - the last meaning THE LEG NEVER RAN. The bare
                  # match accepted all four, so a starved leg scored CONFIRMED.
                  ($out -match "LEGS h1/h4: (first differing block|'[^']*' missing)") -or
                  ($out -match "LEGS h1/h32: (first differing block|'[^']*' missing)") }
       expectedKinds = @('u')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'legs disagree - the unsynced read is worker-count dependent' },

    # ------------------------------------------------------------------ P4-1
    # First of the per-CLUSTER injections. P4-1 was sized at ~126 findings; measured,
    # the 71 unproven deterministic findings rest on only 26 distinct clusters, and one
    # case can name every finding in the cluster it exercises. W23 is the largest.
