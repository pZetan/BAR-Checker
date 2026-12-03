    @{ name    = 'R1-078-feature-rightdir-skewed'
       cluster = 'R1-078 Localisation (feature direction vectors): every feature whose transform is rebuilt past f=600 gets 0.001 added to rightdir y'
       collector = 'the ''fori'' line at every S checkpoint that is a multiple of 600 (chk3_oracle.lua projectSynced), compared per-leg against the embedded baseline; the per-leg ''#B NETPERLEG 33'' block (the engine''s running checksum of every instrumented synced write, echoed every 60 frames, chk3-run.ps1 NetProjection), compared against the embedded baseline moves with it'
       file    = 'rts\Sim\Features\Feature.cpp'
       # CFeature::UpdateTransformAndPhysState (Feature.cpp:528) rebuilds a feature's direction vectors at
       # creation and whenever it moves. The build adds 0.001 to rightdir y afterwards past f=600, a
       # skew small enough to leave collisions alone where the mirrored variant
       # (R1-078-feature-rightdir-mirrored) diverged the game. gs resolves in this TU.
       find    = '	UpdateDirVectors(!def->upright && IsOnGround(), true, 0.0f);' + [char]10 + '	UpdateTransform(pos, true);'
       repl    = '	UpdateDirVectors(!def->upright && IsOnGround(), true, 0.0f); if (gs->frameNum > 600) rightdir.y = rightdir.y + 0.001f;' + [char]10 + '	UpdateTransform(pos, true);'
       # MEASURED 7 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260907-005539-quick vs control runs-v3/20260907-003212-check
       # (hex-float baseline of 7 Sep 2026): at S 1200, 2130 'fori' lines differ, first feature 5: X.y -0.171606481 -> -0.172606483 (every feature whose transform was rebuilt past f=600, map features included, since the skew is applied on every rebuild); the 'u' lines of 15,144 records and 12 projectile lines also move, so the skew is not fully isolated from collisions, but no event and no dump field other than xdir
       # SYNCED-FILE differing blocks: S=210 U=210; UI-FILE differing blocks: L=210
       # wrapper: QUICK (incomplete): FAIL - block 'chk_results_ui|#B L 660' differs  [641 differ, 0 missing, 0 extra of 1660; by stream: chk_results=420 chk_results_ui=210 dump1320-1323=5 dump855-858=5 net=1]  kinds: chk_results[fori=92758 u=15144 p=12] chk_results_ui[u=7556] dump1320-1323[xdir=22040] dump855-858[xdir=17092] net[SYNCRESPONSE=4]  [79.1s]
       # exit 1.
       expectedKinds = @('fori', 'u', 'p', 'xdir', 'SYNCRESPONSE')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'features created or moved past f=600 carry a skewed rightdir: the ''fori'' X-column field names the feature and the value' },
