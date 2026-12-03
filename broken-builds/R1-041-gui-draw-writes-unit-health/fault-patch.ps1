    @{ name    = 'R1-041-gui-draw-writes-unit-health'
       cluster = 'R1-041 draw path writing synced state - the gui unit drawer''s opaque pass writes a synced field (health) while headless legs never draw, so the rendered leg parts company with the headless legs'
       collector = 'LEG AGREEMENT: the common synced blocks compared between the gui leg and the headless legs (chk3-run.ps1 Compare-Legs), plus the gui leg''s own baseline comparison; needs -Mode check with -GuiExe'
       file    = 'rts\Rendering\Units\UnitDrawer.cpp'
       # CUnitDrawerGL4's opaque pass (UnitDrawer.cpp:1685) iterates every unit it draws; only the gui
       # leg draws (CGame::Draw returns early without an active window). Past f=600 the pass subtracts
       # 0.001 health from each drawn unit - a draw-side write into synced state, the class the idea
       # names. The headless exe carries the same line but never reaches it (measured: h1 PASS).
       find    = '			if (!ShouldDrawOpaqueUnit(o, thisPassMask))'
       repl    = '			if (gs->frameNum > 600) o->health -= 0.001f; if (!ShouldDrawOpaqueUnit(o, thisPassMask))'
       # MEASURED 5 Sep 2026. Quick with the headless exe, runs-v3/20260905-134407-quick: 'pass-so-far -
       # 1654 blocks identical' (headless never draws, the write is unreachable, exit 0 by design).
       # Full matrix (-Mode check -HeadlessExe spring-broken-headless.exe -GuiExe spring-broken.exe),
       # runs-v3/20260905-215142-check vs control runs-v3/20260905-104634-check: h1/h4/h32 PASS (1654/
       # 1652/1652 blocks identical); gui FAIL - block 'chk_results_ui|#B EV 660' differs, 1036 of 1652
       # blocks; gui '#B S 660' 500 control-only u lines, e.g. unit 117 health 2000.000000000 ->
       # 1999.991210938 and unit 135 1800.733764648 -> 1800.724975586 (positions identical); LEGS
       # h1/gui: first differing block 'chk_results_ui|#B EV 660' (after 36 identical), h1/h4 and
       # h1/h32 1370 identical; OVERALL: FAIL, exit 1. Retained with spring-broken.exe only: the
       # sweep's headless branch would run the inert headless exe in quick mode and pass.
       expectedKinds = @('u')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'gui parts company with the headless legs while they still agree: a draw-side write reaches synced health on the rendered leg only' },
