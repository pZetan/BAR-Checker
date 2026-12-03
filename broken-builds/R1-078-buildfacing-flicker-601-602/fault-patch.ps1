    @{ name    = 'R1-078-buildfacing-flicker-601-602'
       cluster = 'R1-078 Per-frame arm: every mobile unit''s buildFacing is set to 3 at frame 601 and back to 0 at frame 602, a synced write that no checkpoint record can observe and only the engine''s per-frame checksum can'
       collector = 'the per-leg ''#B NETPERLEG 33'' block (the engine''s running checksum of every instrumented synced write, echoed every 60 frames, chk3-run.ps1 NetProjection), compared against the embedded baseline; every 60-frame ''ori'' line reads 0 on both sides, so the FAIL carries the wrapper''s checksum-only label'
       file    = 'rts\Sim\Units\Unit.cpp'
       # CUnit::Update runs every frame (Unit.cpp:665). The build writes buildFacing = 3 for every unit
       # with a moveDef at frame 601 and buildFacing = 0 at frame 602 (mobile units carry 0, measured on
       # the control). The 'ori' lines at S 600 and S 660 read 0 on both sides; only the engine's
       # running checksum of instrumented writes sees the two writes. gs resolves in this TU. This is
       # the measurement that keeps the per-leg id 33 comparison in place: per-frame reading of the
       # same fields from Lua was measured on 6-7 Sep 2026 at 20 to 50 ms per frame and exhausted the
       # synced Lua handle's allocation cap, so the engine's own checksum is the per-frame arm.
       find    = '	recentDamage *= 0.9f;'
       repl    = '	recentDamage *= 0.9f; if (moveDef != nullptr) { if (gs->frameNum == 601) buildFacing = 3; else if (gs->frameNum == 602) buildFacing = 0; }'
       # MEASURED 7 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260907-003945-quick vs control runs-v3/20260907-003212-check
       # (hex-float baseline of 7 Sep 2026): every synced and UI block identical - the 'ori' lines at S 600 and S 660 read buildFacing 0 on both sides - and the only differing block is 'net|#B NETPERLEG 33', 'SYNCRESPONSE n=219 41a0b6415724288c3c3edf29' -> 'SYNCRESPONSE n=219 617ebfd3ca2e3358fd12f302'; the wrapper prints the checksum-only label
       # SYNCED-FILE: all blocks identical; UI-FILE: all blocks identical
       # wrapper: QUICK (incomplete): FAIL - ID 33 checksum differs; other compared records match. Cause not established. block 'net|#B NETPERLEG 33' differs  [1 differ, 0 missing, 0 extra of 1660; by stream: net=1]  kinds: net[SYNCRESPONSE=4]  [80.1s]
       # exit 1.
       expectedKinds = @('SYNCRESPONSE')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'buildFacing 0 -> 3 -> 0 across frames 601 and 602 on every mobile unit: id 33 differs from frame 660 on, every raw record identical, the checksum-only label' },
