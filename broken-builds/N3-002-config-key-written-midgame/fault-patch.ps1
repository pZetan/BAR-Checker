    @{ name    = 'N3-002-config-key-written-midgame'
       cluster = 'N3-002 On-disk footprint - the configuration half: at f=700 the engine writes a key of its own (ChkFootprintProbe = 1) into the configuration file it was launched with'
       collector = 'the ''cfg <line>'' lines of the ''#B FOOTPRINTPERLEG 0'' block (every line of the leg''s config file after the run, two wall-clock and per-slot lines dropped by exact prefix), compared per-leg against the embedded baseline'
       file    = 'rts\Game\Game.cpp'
       # configHandler->Set (rts/System/Config/ConfigHandler.cpp SetString) writes the changed key to the
       # writable config source at once. At f=700 the build sets ChkFootprintProbe = 1 from CGame::SimFrame.
       # gs and configHandler resolve in this TU. Checker addition (chk3-run.ps1): the per-leg footprint
       # block; the post-run config file was measured stable across five base runs except the two dropped
       # lines.
       find    = '	good_fpu_control_registers("CGame::SimFrame");'
       repl    = '	good_fpu_control_registers("CGame::SimFrame"); if (gs->frameNum == 700) configHandler->Set("ChkFootprintProbe", 1);'
       # MEASURED 6 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260906-055936-quick
       # vs control runs-v3/20260906-055535-check: h1-footprint.txt gains one line, 'cfg ChkFootprintProbe = 1'
       # (the engine wrote the key into the launch config at f=700); every other block identical (1657 of
       # 1658); wrapper "QUICK (incomplete): FAIL - block 'footprint|#B FOOTPRINTPERLEG 0' differs [1 differ, 0
       # missing, 0 extra of 1658; by stream: footprint=1] kinds: footprint[cfg=1]", exit 1. (Identical outcome
       # in the first measurement, runs-v3/20260906-043419-quick vs control 042117-check.)
       expectedKinds = @('cfg')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'a config key written mid-game: ''cfg ChkFootprintProbe = 1'' appears in FOOTPRINTPERLEG' },
