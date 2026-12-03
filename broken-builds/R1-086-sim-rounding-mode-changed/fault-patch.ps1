    @{ name    = 'R1-086-sim-rounding-mode-changed'
       cluster = 'R1-086 Floating-point conformance of the build - the rounding-mode half: the sim runs with the FPU rounding mode set to round-down past f=600, so every synced floating-point result drifts from the reference'
       collector = 'the S/U/SD/UD records (position, velocity, health, weapon and piece state of every unit at every checkpoint), the dumps and the NET SYNCRESPONSE checksums, compared per-leg against the embedded baseline'
       file    = 'rts\Game\Game.cpp'
       # CGame::SimFrame calls good_fpu_control_registers("CGame::SimFrame") at the top of every frame to
       # verify the MXCSR / x87 control words. Right after that check the build sets
       # streflop::fesetround(streflop::FE_DOWNWARD) once past f=600, so the frame's sim arithmetic rounds
       # toward minus infinity; the engine's own check logs the mismatch as a Sync warning on the next
       # frame and the build re-sets the mode after every check. gs resolves in this TU.
       find    = '	good_fpu_control_registers("CGame::SimFrame");'
       repl    = '	good_fpu_control_registers("CGame::SimFrame"); if (gs->frameNum > 600) streflop::fesetround(streflop::FE_DOWNWARD);'
       # MEASURED 6 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260906-004912-quick
       # vs control runs-v3/20260906-004424-check (the restored a437ae7b content, before the f=12960 R1-012 phases were added; the build was re-judged as declared in the 6 Sep 2026 01:44 sweep on the final content): console from f=602 every frame 'Warning:
       # [good_fpu_control_registers] Sync warning: (env.sse_mode) MXCSR 0x3F80 instead of 0x1D00 or 0x1F80'
       # (rounding-control bits 13-14 = round down); S 600 identical, first divergent '#B S 660' (6606
       # control lines vs 6611 run lines, 553 control-only / 558 run-only), e.g. unit 117 x 7121.266113281
       # -> 7121.244140625 and unit 176 health 301.473999023 -> 300.508209229; 1117 of 1654 blocks differ
       # (chk_results=723 chk_results_ui=383 dumps 10 net 1), 0 missing; kinds chk_results[f=1498276
       # pc=228808 u=139690 wpn=41316 ...]. Wrapper "QUICK (incomplete): FAIL - block 'chk_results_ui|#B EV
       # 660' differs", exit 1. (First measured 5 Sep 2026, runs-v3/20260905-233141-quick, same first
       # divergent block.)
       expectedKinds = @('u', 'pc', 'wpn', 'f')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'sim rounding mode set to round-down past f=600: every synced float record drifts from S 660 and the engine''s own FPU check warns every frame' },
