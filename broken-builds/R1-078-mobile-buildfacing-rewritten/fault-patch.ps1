    @{ name    = 'R1-078-mobile-buildfacing-rewritten'
       cluster = 'R1-078 Instrumented fields at every checkpoint - the unit half: past f=600 every mobile unit''s buildFacing is rewritten to 3 on each SlowUpdate, a synced field no record carried between the two dump frames'
       collector = 'the ''ori'' record in every ''#B S <f>'' block (chk3_oracle.lua projectSynced): frontdir, updir, rightdir, midPos, aimPos and buildFacing of every unit, raw, compared per-leg against the embedded baseline; the per-leg ''#B NETPERLEG 33'' block (the engine''s running checksum of every instrumented synced write, echoed every 60 frames, chk3-run.ps1 NetProjection), compared against the embedded baseline moves with it'
       file    = 'rts\Sim\Units\Unit.cpp'
       # CSolidObject::buildFacing is a SyncedSshort (SolidObject.h:374): every write feeds the engine's
       # sync checksum, but for a mobile unit nothing reads it after creation (the yardmap rotation in
       # GetGroundBlockingMaskAtPos and GameHelper::TestUnitBuildSquare applies only to objects with a
       # block map), and the state dump does not print it. So before this change a wrong value here was
       # visible ONLY through the id-33 checksum. The build sets it to 3 for every unit with a moveDef on
       # each SlowUpdate past f=600 (Unit.cpp:978 CUnit::SlowUpdate; gs resolves in this TU). Checker
       # addition (chk3_oracle.lua): the 'ori' line per unit per S checkpoint.
       find    = '	repairAmount = 0.0f;'
       repl    = '	repairAmount = 0.0f; if (gs->frameNum > 600 && moveDef != nullptr) buildFacing = 3;'
       # MEASURED 6 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260906-170232-quick
       # vs control runs-v3/20260906-165244-check: 211 of 1660 blocks differ - every '#B S <f>' block from
       # S 660 to S 13200 (210) and the id-33 checksum line - and NOTHING else: measure.py 'SYNCED-FILE
       # differing blocks: S=210', 'UI-FILE: all blocks identical', and the only raw-file lines that differ
       # outside 'ori' are the R4-dropped 'grp GameID=' / 'grp ainame_' lines. At S 660, 435 of the 541 'ori'
       # lines differ (every unit with a moveDef) and only in the last field, e.g. 'ori 117 0.538990080
       # -0.010489081 -0.842236817 -0.021882124 0.999406278 -0.026449950 0.842017829 0.032686263 0.538442850
       # 7121.226562500 54.873806000 2652.040771484 7121.226562500 54.873806000 2652.040771484 0' -> the same
       # line ending '... 3'; at S 13200, 127 lines. Wrapper "QUICK (incomplete): FAIL - block
       # 'chk_results|#B S 660' differs [211 differ, 0 missing, 0 extra of 1660; by stream: chk_results=210
       # net=1] kinds: chk_results[ori=56598] net[SYNCRESPONSE=4]", exit 1.
       expectedKinds = @('ori', 'SYNCRESPONSE')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'mobile units'' buildFacing rewritten to 3 past f=600: the ''ori'' line''s last field goes 0 -> 3 for every mobile unit at every checkpoint from S 660 on' },
