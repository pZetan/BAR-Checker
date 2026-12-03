    @{ name    = 'R1-078-dump-piece-visible-swapped'
       cluster = 'R1-078 Dump projection identity (Main 1a): past f=600 the state dump prints the second piece''s visible flag on the third piece''s line and vice versa, so every unit''s multiset of visible flags is unchanged while their assignment to pieces is not'
       collector = 'the id-anchored sorted dump projection with the piece ordinal and name in the prefix (chk3-run.ps1 BlockDigests, ''u<id>/pc<n>:<name>|'' before each kept piece line), compared per-leg against the embedded baseline. The simulation is untouched, so id 33 cannot move: this projection is the only detector'
       file    = 'rts\System\Sync\DumpState.cpp'
       # DumpState writes one 'visible:' line per named piece of a unit (DumpState.cpp:472). Before this
       # change the projection prefixed kept lines with the owning unit only and sorted them, so two
       # pieces' flags swapped between them compared equal (the same multiset). The build swaps the
       # flags of pieces at indices 1 and 2 past f=600 for every unit with more than two pieces. gs
       # resolves in this TU. Checker change (chk3-run.ps1): the prefix carries the piece ordinal and
       # name, or the weapon number, and resets at every three-tab line.
       find    = '			file << "\\t\\t\\t\\tvisible: " << lmp.GetScriptVisible() << "\' + [char]10 + '";'
       repl    = '			{ const size_t chkI = &lmp - pieces.data(); const bool chkSwap = (gs->frameNum > 600 && pieces.size() > 2 && (chkI == 1 || chkI == 2)); file << "\\t\\t\\t\\tvisible: " << (chkSwap ? pieces[3 - chkI].GetScriptVisible() : lmp.GetScriptVisible()) << "\' + [char]10 + '"; }'
       # MEASURED 7 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260907-010606-quick
       # vs control runs-v3/20260907-003212-check (hex-float baseline of 7 Sep 2026): every synced and UI block
       # identical, the id-33 checksum line identical (the simulation is untouched), and the ten dump blocks
       # differ - 5 of 855-858, 5 of 1320-1323. In the 1320 dump 32 piece-anchored 'visible:' lines differ
       # per frame, first unit 21355: 'u21355/pc2:aimy1|visible: 0' -> 'visible: 1' and 'u21355/pc3:torso|
       # visible: 1' -> 'visible: 0' - the same two flags on swapped pieces. The wrapper's kinds attribution
       # is EMPTY by construction: MovedKinds compares raw lines as a multiset and the multiset is unchanged;
       # only the anchored digest sees the swap, which is the point of the fix. Wrapper "QUICK (incomplete):
       # FAIL - block 'dump1320-1323|frame: 1320, seed: 20260825' differs [10 differ, 0 missing, 0 extra of
       # 1660; by stream: dump1320-1323=5 dump855-858=5]", exit 1. Before the fix (unit-only prefix, 6 Sep
       # 2026) this build would have PASSed.
       # No expectedKinds: a FAIL-EXIT verdict carries no 'kinds:' part (as PROCDEATH-nonzero-exit).
       sigName = 'two pieces'' visible flags swapped in the dump past f=600: the multiset per unit is unchanged, the piece-anchored lines differ, id 33 identical' },
