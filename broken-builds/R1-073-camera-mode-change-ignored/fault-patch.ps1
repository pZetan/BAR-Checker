    @{ name    = 'R1-073-camera-mode-change-ignored'
       cluster = 'R1-073 Camera mode changes - the mode-change half: past f=600 Spring.SetCameraState returns true without applying the requested state, so the scripted mode changes at f=700 (4), 1000 (1, the box camera) and 1300 (3) never happen'
       collector = 'the ''cam <mode> <name>'' line in every ''#B GUIPERLEG'' block (the controller state, Spring.GetCameraState, sampled from GameFrame), and the applied camera in the ''#B GUIPERLEG box'' / ''pick'' blocks (draw path), compared per-leg against the embedded baseline'
       file    = 'rts\Lua\LuaUnsyncedCtrl.cpp'
       # LuaUnsyncedCtrl::SetCameraState (LuaUnsyncedCtrl.cpp:1293) applies the parsed state through
       # camHandler->SetState. Past f=600 the build skips the call and reports success. gs resolves in this
       # TU. Checker additions (chk3_oracle_ui.lua): the 'cam' line in projectDraw and the scripted
       # Spring.SetCameraState mode changes at f=700 (mode 4), 1000 (mode 1, the overhead camera above the
       # N2-016 Gaia group) and 1300 (mode 3) in widget:GameFrame, transition time 0. 7 Sep 2026: the line
       # carries the controller state only (mode, name); the applied position and direction are recorded on
       # the draw path in the '#B GUIPERLEG box' and 'pick' blocks (see N2-016 / R1-015).
       find    = '	const bool retval = camHandler->SetState(hasState ? ParseCamStateMap(L, 1) : camHandler->GetState());'
       repl    = '	const bool retval = (gs->frameNum > 600) ? true : camHandler->SetState(hasState ? ParseCamStateMap(L, 1) : camHandler->GetState());'
       # MEASURED 7 Sep 2026 (draw-path redo), -Mode quick -HeadlessExe spring-broken-headless.exe,
       # runs-v3/20260907-121524-quick vs control runs-v3/20260907-120956-check: the control's 'cam' line
       # takes 'cam 3 rot' at the start, 'cam 4 free' from GUIPERLEG 720, 'cam 1 ta' at 1200, 'cam 3 rot' from
       # 1440 and 'cam 1 ta' at 13200; the run holds 'cam 3 rot' in every block - none of the scripted
       # changes was applied - and, the box and pick cameras never having been applied either, the '#B
       # GUIPERLEG box' block carries the start camera with empty rectangles ('boxAunits none', 'boxBunits
       # none') and the 'pick' grid reads other ground points. First divergent '#B GUIPERLEG 720', 6 of
       # 1781 blocks differ; wrapper "QUICK (incomplete): FAIL - block 'chk_results_ui|#B GUIPERLEG 720'
       # differs [6 differ, 0 missing, 0 extra of 1781; by stream: chk_results_ui=6] kinds:
       # chk_results_ui[pick=50 cam=12 boxArect=2 boxBrect=2 boxBunits=2]", exit 1. (First measurements,
       # 6 Sep 2026, with the applied position in the line: runs-v3/20260906-060247-quick and 043940-quick,
       # 53 blocks, the same kind.)
       expectedKinds = @('cam')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'camera mode changes ignored past f=600: the ''cam'' line keeps ''3 rot'' while the control switches to 4, 1 and 3, and the box and pick cameras are never applied' },
