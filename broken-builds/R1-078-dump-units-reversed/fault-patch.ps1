    @{ name    = 'R1-078-dump-units-reversed'
       cluster = 'R1-078 Sync-response agreement - the order-insensitivity half (a documented exit-0 case): past f=600 the state dump walks the unit container in reverse, so every projected field keeps its value but arrives in a different order'
       collector = 'the id-anchored, sorted dump projection (chk3-run.ps1 BlockDigests: each kept line prefixed with its owning object id and the block sorted before hashing) - the build must PASS the per-leg comparison in quick mode, proving that the same values in a different order no longer fail it'
       file    = 'rts\System\Sync\DumpState.cpp'
       # DumpState walks unitHandler's active units in container order (DumpState.cpp:433). Past f=600 the
       # build walks them last to first. gs resolves in this TU. Before the checker change the projection
       # hashed the kept lines in file order and this build would have FAILed with identical values (P2-2).
       find    = '	for (const CUnit* u: activeUnits) {'
       repl    = '	for (size_t chki = 0; chki < activeUnits.size(); ++chki) { const CUnit* u = activeUnits[(gs->frameNum > 600) ? (activeUnits.size() - 1 - chki) : chki];'
       # MEASURED 6 Sep 2026. Quick, -Mode quick -HeadlessExe spring-broken-headless.exe,
       # runs-v3/20260906-060734-quick vs control runs-v3/20260906-055535-check: 'QUICK (incomplete):
       # pass-so-far - 1658 blocks identical', exit 0 - the reversed unit walk past f=600 leaves every
       # projected dump field's sorted multiset identical, the documented exit-0 case (also
       # runs-v3/20260906-050216-quick vs control 045534-check). Full matrix with the headless binary and
       # the stock gui, runs-v3/20260906-044806-check vs control 042117-check: h1/h4/h32/gui all PASS their
       # baseline comparison; the reordered runs' whole-dump digests agree with each other (h1 = h4 = h32:
       # 855-858 a8778c944f5268885fd48dd661599900..., 1320-1323 e73fbe331172fe0ae8683efbaf1927af...) and
       # differ from the stock gui's, so that run's 'LEGS h1/gui: first differing block runsonly|#B RUNSDUMP
       # 1320-1323' is the mixed-binary disagreement the rules call trivial, not a verdict on this build;
       # the sweep runs it in quick mode.
       # RE-MEASURED 7 Sep 2026 on the hex-float baseline, runs-v3/20260907-010007-quick vs control runs-v3/20260907-003212-check: the reversed unit walk past f=600 leaves every piece- and weapon-anchored kept line's sorted multiset identical SYNCED-FILE: all blocks identical; UI-FILE: all blocks identical; wrapper: QUICK (incomplete): pass-so-far - 1660 blocks identical  [82.2s]; exit 0.
       expectedExit = 0   # documented exit-0 case: the sweep requires this exit code
       # No expectedKinds: a FAIL-EXIT verdict carries no 'kinds:' part (as PROCDEATH-nonzero-exit).
       sigName = 'a reversed unit walk in the dump past f=600: identical values in a different order PASS the per-leg comparison' },
