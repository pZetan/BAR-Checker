    @{ name    = 'R1-084-sim-loop-hangs-at-900'
       cluster = 'R1-084 Hang without exit on any leg - the sim-thread half: the sim loop stops advancing at f=900 without exiting (a sleep loop that never returns), so the leg produces no further checkpoint output'
       collector = 'the wrapper''s per-leg wall-clock timeout (TimeoutMinutes = 10: ''[h1] TIMEOUT - killing'', Stop-Process) feeding the exit-code arm (FAIL-EXIT(-1)) and the stream-completeness arm (the stream ends at PERLEG 900)'
       file    = 'rts\Game\Game.cpp'
       # CGame::SimFrame is the per-frame sim entry. At f=900 the build enters an endless
       # spring_sleep(spring_msecs(1000)) loop on the sim thread, so no later frame is simulated and no
       # checkpoint after 900 is written; the process neither exits nor crashes. gs and spring_sleep
       # resolve in this TU. The frame is above the f=600 guard convention.
       find    = '	good_fpu_control_registers("CGame::SimFrame");'
       repl    = '	good_fpu_control_registers("CGame::SimFrame"); if (gs->frameNum == 900) { for (;;) { spring_sleep(spring_msecs(1000)); } }'
       # MEASURED 6 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260906-005819-quick
       # vs control runs-v3/20260906-004424-check (the restored a437ae7b content, before the f=12960 R1-012 phases were added; the build was re-judged as declared in the 6 Sep 2026 01:44 sweep on the final content): the synced stream ends at '#B U 900' / '#B PERLEG 900'
       # (70 of 843 blocks); the console's last frame tag is [f=0000855]; one dump (dump855-858) written,
       # dump1320-1323 absent; the wrapper printed '[h1] TIMEOUT - killing' at the 10-minute mark, '[h1]
       # FAIL-EXIT(-1) exit=-1 dumps=1', 'QUICK RESULT: FAIL-EXIT(-1)', exit 1, 607 s wall. The engine's
       # own HangTimeout = 600 (leg config) did not end the process first; the wrapper's kill did. (First
       # measured 5 Sep 2026, runs-v3/20260905-233424-quick, same ending.)
       # No expectedKinds: a FAIL-EXIT verdict carries no 'kinds:' part (as PROCDEATH-nonzero-exit).
       sigName = 'the sim loop hangs at f=900 without exiting: the stream ends at PERLEG 900 and the wrapper''s 10-minute timeout kills the leg, FAIL-EXIT(-1)' },
