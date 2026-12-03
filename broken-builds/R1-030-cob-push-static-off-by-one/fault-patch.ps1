    @{ name    = 'R1-030-cob-push-static-off-by-one'
       cluster = 'R1-030 COB script execution equivalence under load - manifestation 1: a bytecode operand read that pushes a wrong value into synced script state (the idea names a predecode reading one past the data stack); the wake-scheduling manifestation is held by the retained W16-cob-thread-wake-shift'
       collector = 'the synced deep projection''s per-piece transforms (chk3_oracle.lua projectSyncedDeep ''pc'' lines, Spring.GetUnitPiecePosDir for the first six pieces of every unit), the S/U ''u'' lines and the SD ''wpn'' vectors, compared by the wrapper against the embedded baseline'
       file    = 'rts\Sim\Units\Scripts\CobThread.cpp'
       # The COB interpreter's PUSH_STATIC opcode (CobThread.cpp:468) pushes a script static
       # variable onto the data stack; BAR's COB units (armpw.cob, corak.cob and the other .cob
       # scripts in scripts/Units) keep animation and aiming state in statics. Past f=600 every
       # static read is off by one, so the script branches and piece motion that depend on it
       # diverge. gs resolves in this TU (G1-cob-rand-returns-min uses it here).
       find    = '					PushDataStack(cobInst->staticVars[r1]);'
       repl    = '					PushDataStack(cobInst->staticVars[r1] + ((gs->frameNum > 600) ? 1 : 0));'
       # MEASURED 5 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260905-214940-quick
       # vs control runs-v3/20260905-104634-check: S 600 identical; first divergent blocks '#B S 660'
       # and '#B EV 660'; 1111 of 1654 blocks differ (chk_results=724 chk_results_ui=376 dumps 10 net 1),
       # 0 missing; kinds pc=152380 u=102236 wpn=37222 (chk_results) - the piece transforms of the COB
       # units move first and the u/wpn lines follow. Wrapper "QUICK (incomplete): FAIL - block
       # 'chk_results_ui|#B EV 660' differs", exit 1.
       expectedKinds = @('pc', 'u', 'wpn')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'COB static reads off by one past f=600: piece transforms, unit and weapon lines move from the first post-600 checkpoint' },
