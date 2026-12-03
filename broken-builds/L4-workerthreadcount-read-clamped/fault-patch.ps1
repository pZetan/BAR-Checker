    @{ name    = 'L4-workerthreadcount-read-clamped'
       cluster = 'L4 thread-pool width arms (row 612) - the per-leg config readback'
       collector = "'cfg wtc=<n>' line of every '#B PERLEG <f>' block (chk3_oracle.lua projectPerLeg, Spring.GetConfigInt('WorkerThreadCount', -1)) vs each leg's own baseline; needs -Mode check, only the h32 leg crosses the clamp"
       file    = 'rts\Lua\LuaUnsyncedRead.cpp'
       find    = "		lua_pushinteger(L, configHandler->GetIntSafe(key, luaL_optint(L, 2, 0)));"
       repl    = "		{ const int chkV = configHandler->GetIntSafe(key, luaL_optint(L, 2, 0)); const bool chkWtc = (std::string(key) == `"WorkerThreadCount`"); lua_pushinteger(L, ((gs->frameNum > 600) && chkWtc && (chkV > 8)) ? 8 : chkV); }"
       needsFullMatrix = $true
       # LuaUnsyncedRead::GetConfigInt (LuaUnsyncedRead.cpp:4755-4766): the oracle passes
       # a default, so the read takes the GetIntSafe branch at :4759; past f=600 a
       # WorkerThreadCount above 8 reads as 8.
       # FAILED ATTEMPT (its exe deleted 3 Sep 2026 at the user's direction; the attempt is recorded in this note; it was named spring-broken-headless.exe.noop-line4761-
       # retained): the same clamp on the GetInt branch at :4761, which the oracle's call
       # never reaches - full check PASSED on all four legs, h32 still reading 32.
       # MEASURED 3 Sep 2026 (-Mode check): OVERALL FAIL; h32 FAIL 210 of 1651 blocks -
       # every '#B PERLEG' block from 660 to 13200, each differing only in its cfg line
       # ('cfg wtc=32' ctl vs 'cfg wtc=8' brk, 11 blocks before 660 unchanged); h1 (1),
       # h4 (4) and gui (-1, no config staged) PASS, every other block on every leg
       # identical; all ph lines ok. (control baseline-v3 of runs-v3/20260903-000222-check
       # vs broken runs-v3/20260903-010357-check)
       expectedKinds = @('cfg')   # record kinds this build must move (sweep signature; h32 leg, needsFullMatrix)
       sigName = 'the 32-thread leg reads its own thread count as 8 after f=600; the other legs are untouched' },
