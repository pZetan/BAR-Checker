    @{ name    = 'R1-078-feature-aimpos-raised'
       cluster = 'R1-078 Instrumented fields at every checkpoint - the isolated feature half: every feature created past f=600 gets its aimPos one elmo higher than relAimPos says, a synced field nothing in this content reads'
       collector = 'the ''fori'' record in every ''#B S <f>'' block with f a multiple of 600 (chk3_oracle.lua projectSynced): front, X and up columns and midPos/aimPos of every feature, raw, compared per-leg against the embedded baseline; the per-leg ''#B NETPERLEG 33'' block (the engine''s running checksum of every instrumented synced write, echoed every 60 frames, chk3-run.ps1 NetProjection), compared against the embedded baseline moves with it'
       file    = 'rts\Sim\Features\Feature.cpp'
       # CFeature::Initialize computes midPos and aimPos from the def's relative offsets
       # (Feature.cpp:232 UpdateMidAndAimPos, SolidObject.h:153). Past f=600 the build raises aimPos by one
       # elmo right after that call, so every wreck created from then on carries a synced aim position no
       # record held between the two dump frames and nothing in this content reads (no attack-feature
       # orders are issued, explosions and collisions use pos and midPos). gs resolves in this TU. Checker
       # addition (chk3_oracle.lua): the 'fori' line per feature at every S checkpoint that is a multiple
       # of 600.
       find    = '	UpdateMidAndAimPos();' + [char]10 + '	UpdateTransformAndPhysState();'
       repl    = '	UpdateMidAndAimPos(); if (gs->frameNum > 600) aimPos.y += 1.0f;' + [char]10 + '	UpdateTransformAndPhysState();'
       # MEASURED 6 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260906-172543-quick
       # vs control runs-v3/20260906-165244-check: 22 of 1660 blocks differ - the 21 sampled S blocks from
       # S 1200 to S 13200 and the id-33 checksum line - and nothing else (measure.py 'SYNCED-FILE differing
       # blocks: S=21', 'UI-FILE: all blocks identical'; no raw-file line outside 'fori' differs except the
       # R4-dropped 'grp GameID=' / 'grp ainame_' lines; the S 600 sample is identical). At S 1200 and at
       # S 13200, 18 features differ (36 lines), only in the aimPos y field, e.g. 'fori 657 -0.450834930
       # -0.032332920 -0.892011702 -0.892554343 0.006504814 0.450873435 -0.008775820 0.999451637 -0.031791974
       # 7879.985839844 72.903442383 2634.507812500 7879.985839844 72.903442383 2634.507812500' -> the same
       # line ending '... 7879.985839844 73.903442383 2634.507812500'. Wrapper "QUICK (incomplete): FAIL -
       # block 'chk_results|#B S 1200' differs [22 differ, 0 missing, 0 extra of 1660; by stream:
       # chk_results=21 net=1] kinds: chk_results[fori=756] net[SYNCRESPONSE=4]", exit 1.
       expectedKinds = @('fori', 'SYNCRESPONSE')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'wrecks created past f=600 carry an aimPos one elmo above their midPos: their ''fori'' lines differ in the last three fields at every sampled checkpoint from S 1200 on, everything else identical' },
