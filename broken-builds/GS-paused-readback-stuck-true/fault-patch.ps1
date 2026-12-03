    @{ name    = 'GS-paused-readback-stuck-true'
       cluster = 'CODE-ENUMERATED row 722 - frame/speed readback (the L stream gs record)'
       collector = "'gs <frame> <paused>' line of every L block (chk3_oracle_ui.lua:284, Spring.GetGameFrame + the third return of Spring.GetGameSpeed) vs embedded baseline"
       file    = 'rts\Lua\LuaUnsyncedRead.cpp'
       find    = "	lua_pushboolean(L, gs->paused);"
       repl    = "	lua_pushboolean(L, gs->paused || (gs->frameNum > 600));"
       # LuaUnsyncedRead::GetGameSpeed (LuaUnsyncedRead.cpp:3607-3613) pushes
       # wantedSpeedFactor, speedFactor and paused; past f=600 the paused flag reads
       # true while the sim keeps running.
       # MEASURED 3 Sep 2026: exit 1, 210 of 1653 blocks - every '#B L' block from L 660
       # to L 13200 (one per checkpoint past 600), each differing only in its gs line
       # ('gs 660 false' ctl vs 'gs 660 true' brk); every S, U, EV and dump block
       # identical; all ph lines ok. (control baseline-v3 of runs-v3/20260903-000222-check
       # vs broken runs-v3/20260903-004948-quick)
       expectedKinds = @('gs')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'the L view reads the game as paused while every synced record shows it running' },
