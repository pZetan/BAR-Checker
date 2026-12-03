    @{ name    = 'N2-019-lua-table-length-short'
       cluster = 'N2-019 Lua language semantics - the table length operator returns one less than the language guarantees'
       collector = 'the wrapper''s stream-completeness arm and exit-code arm: BAR''s LuaRules fails to load under the changed semantics, no gadget (the pinned oracle included) runs, no block is written, and the wrapper''s per-leg timeout kills the engine'
       file    = 'rts\lib\lua\src\lvm.cpp'
       # OP_LEN in luaV_execute (lvm.cpp:543) returns luaH_getn for tables. The fault returns one
       # less for every table with more than one element. No frame counter is reachable inside the
       # VM, so the fault is guard-free.
       find    = '            setnvalue(ra, cast_num(luaH_getn(hvalue(rb))));'
       repl    = '            { const int chkn = luaH_getn(hvalue(rb)); setnvalue(ra, cast_num((chkn > 1) ? (chkn - 1) : chkn)); }'
       # MEASURED 5 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260905-124914-quick
       # vs control runs-v3/20260905-104634-check: the LuaRules load fails ('[LuaRules::RunCallInTraceback]
       # error=2 callin=LoadCode ... LuaRules/Gadgets/game_initial_spawn.lua:179: too small upper limit (0)
       # given to math.random()') and LuaUI's barwidgets.lua:1155 errors; no gadget runs, no block is
       # written (0 of 843), the engine never quits by itself and the wrapper kills it at the leg timeout:
       # '[h1] FAIL-EXIT(-1)', 'QUICK RESULT: FAIL-EXIT(-1)' after 662 s, exit 1.
       # No expectedKinds: a FAIL-EXIT verdict carries no 'kinds:' part (as PROCDEATH-nonzero-exit).
       sigName = 'table length off by one: LuaRules fails to load, no block is ever written, wrapper timeout FAIL-EXIT(-1)' },
