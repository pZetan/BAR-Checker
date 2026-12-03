    @{ name    = 'R1-078-dirvector-write-order-swapped'
       cluster = 'R1-078 The accepted exception (a known false rejection, not a detected regression): past f=600 CSolidObject::UpdateDirVectors writes updir before frontdir and rightdir, the same three values in a different order'
       collector = 'the per-leg ''#B NETPERLEG 33'' block (the engine''s running checksum of every instrumented synced write, echoed every 60 frames, chk3-run.ps1 NetProjection), compared against the embedded baseline - it hashes the SEQUENCE of writes, so this build fails on that block alone while every raw record on every leg is identical; the wrapper prints the checksum-only label ''ID 33 checksum differs; other compared records match. Cause not established.'''
       file    = 'rts\Sim\Objects\SolidObject.cpp'
       # CSolidObject::UpdateDirVectors (SolidObject.cpp:435) assigns frontdir, rightdir and updir; each
       # component write feeds the sync checksum (SyncedPrimitive.h:72 -> SyncChecker.cpp CSyncChecker::Sync,
       # a chained hash, so the ORDER of writes is part of the value). The build writes updir first past
       # f=600; neither quat nor fDir depends on updir, so every resulting value is bit-identical. gs
       # resolves in this TU. This is the behaviour-preserving reorder rule 3 protects, and the operator
       # accepted the exception on 7 Sep 2026: the per-leg id 33 comparison stays as the per-frame arm
       # (the Lua per-frame alternative measured at 20-50 ms per frame and out of memory), so a legitimate
       # reorder, a value that reverts within a frame, or a differently built binary all produce this one
       # labelled FAIL, and the operator establishes the cause and re-baselines. The build is retained as
       # the documented false rejection, not as a detected engine regression.
       find    = '	frontdir = quat * fDir;' + [char]10 + '	rightdir = quat * rDir;' + [char]10 + '	updir = uDir;'
       repl    = '	if (gs->frameNum > 600) { updir = uDir; frontdir = quat * fDir; rightdir = quat * rDir; } else { frontdir = quat * fDir; rightdir = quat * rDir; updir = uDir; }'
       # MEASURED 6 Sep 2026 twice. (1) As the sweep runs it, -Mode check -HeadlessExe spring-broken-headless.exe
       # with the stock gui, runs-v3/20260906-170833-check vs control runs-v3/20260906-165244-check: every
       # synced and UI block identical (measure.py); h1, h4 and h32 each 'FAIL - block net|#B NETPERLEG 33
       # differs [1 differ, 0 missing, 0 extra of 1660/1658; by stream: net=1] kinds: net[SYNCRESPONSE=4]',
       # gui (stock binary) 'PASS - 1658 blocks identical', 'LEGS h1/gui: first differing block net|#B
       # RUNSNET 33 (after 1365 identical)' (the mixed-binary disagreement), 'OVERALL: FAIL', exit 1.
       # (2) Same binary on all four legs, -Mode check -HeadlessExe spring-broken-headless.exe -GuiExe
       # spring-broken.exe, runs-v3/20260906-172213-check: all four legs 'FAIL - block net|#B NETPERLEG 33
       # differs [1 differ, 0 missing, 0 extra ...] kinds: net[SYNCRESPONSE=4]' and NOTHING else;
       # 'leg-agreement blocks compared: h1/gui=1374 h1/h32=1374 h1/h4=1374' with no differing block - the
       # four runs agree on every block including '#B RUNSNET 33' ('SYNCRESPONSE n=219
       # a0cba5dcd340b4a8b6892684' on h1, h4, h32 and gui; control 41a0b6415724288c3c3edf29) and '#B NETSEQ
       # 33'; 'OVERALL: FAIL [101.4s wall]', exit 1. Every record ('ori', 'u', 'pc', both dumps) is
       # identical to the baseline. RE-MEASURED 7 Sep 2026 on the hex-float baseline, runs-v3/20260907-010205-check vs control runs-v3/20260907-003212-check: same binary on all four legs (-GuiExe spring-broken.exe): every leg FAILs on 'net|#B NETPERLEG 33' alone with the checksum-only label ('SYNCRESPONSE n=219 a0cba5dcd340b4a8b6892684' on h1, h4, h32 and gui; control 41a0b6415724288c3c3edf29), every raw record identical, and the four runs agree on every block including '#B RUNSNET 33' and '#B NETSEQ 33' (no LEGS line) SYNCED-FILE: all blocks identical; UI-FILE: all blocks identical; wrapper: h1: FAIL - ID 33 checksum differs; other compared records match. Cause not established. block 'net|#B NETPERLEG 33' differs  [1 differ, 0 missing, 0 extra of 1660; by stream: net=1]  kinds: net[SYNCRESPONSE=4] | h4: FAIL - ID 33 checksum differs; other compared records match. Cause not established. block 'net|#B NETPERLEG 33' differs  [1 differ, 0 missing, 0 extra of 1658; by stream: net=1]  kinds: net[SYNCRESPONSE=4] | h32: FAIL - ID 33 checksum differs; other compared records match. Cause not established. block 'net|#B NETPERLEG 33' differs  [1 differ, 0 missing, 0 extra of 1658; by stream: net=1]  kinds: net[SYNCRESPONSE=4] | gui: FAIL - ID 33 checksum differs; other compared records match. Cause not established. block 'net|#B NETPERLEG 33' differs  [1 differ, 0 missing, 0 extra of 1658; by stream: net=1]  kinds: net[SYNCRESPONSE=4] | OVERALL: FAIL   [107.7s wall]; exit 1.
       needsFullMatrix = $true   # detects on another leg than h1 or between legs; the sweep runs -Mode check for it
       expectedKinds = @('SYNCRESPONSE')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'the same three direction-vector values written in a different order past f=600: every record identical, the id-33 checksum line differs with the checksum-only label - the accepted rule-3 exception' },
