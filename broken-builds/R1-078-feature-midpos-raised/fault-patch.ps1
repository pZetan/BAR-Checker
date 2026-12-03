    @{ name    = 'R1-078-feature-midpos-raised'
       cluster = 'R1-078 Localisation (feature midPos): every feature created past f=600 gets its midPos one elmo higher than relMidPos says'
       collector = 'the ''fori'' line at every S checkpoint that is a multiple of 600 (chk3_oracle.lua projectSynced: front, X, up columns, midPos, aimPos per feature, exact hex floats), compared per-leg against the embedded baseline; the per-leg ''#B NETPERLEG 33'' block (the engine''s running checksum of every instrumented synced write, echoed every 60 frames, chk3-run.ps1 NetProjection), compared against the embedded baseline moves with it'
       file    = 'rts\Sim\Features\Feature.cpp'
       # CFeature::Initialize computes midPos and aimPos from the def's offsets (Feature.cpp:232). The
       # build raises midPos by one elmo right after that call for features created past f=600. gs
       # resolves in this TU.
       find    = '	UpdateMidAndAimPos();' + [char]10 + '	UpdateTransformAndPhysState();'
       repl    = '	UpdateMidAndAimPos(); if (gs->frameNum > 600) midPos.y += 1.0f;' + [char]10 + '	UpdateTransformAndPhysState();'
       # MEASURED 7 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260907-005231-quick vs control runs-v3/20260907-003212-check
       # (hex-float baseline of 7 Sep 2026): at S 1200, 18 'fori' lines differ (the 18 wrecks created past f=600), first feature 657: mid.y 72.9034424 -> 73.9034424, every other field identical; the two dumps' midPos lines move for the same features; 32 of 1660 blocks differ and nothing else (measure.py S=21 only, UI identical)
       # SYNCED-FILE differing blocks: S=21; UI-FILE: all blocks identical
       # wrapper: QUICK (incomplete): FAIL - block 'chk_results|#B S 1200' differs  [32 differ, 0 missing, 0 extra of 1660; by stream: chk_results=21 dump855-858=5 dump1320-1323=5 net=1]  kinds: chk_results[fori=756] dump1320-1323[midPos=180] dump855-858[midPos=140] net[SYNCRESPONSE=4]  [80.1s]
       # exit 1.
       expectedKinds = @('fori', 'midPos', 'SYNCRESPONSE')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'wrecks created past f=600 carry a midPos one elmo high: the ''fori'' midPos field names the feature and the value' },
