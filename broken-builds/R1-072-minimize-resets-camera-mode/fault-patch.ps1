    @{ name    = 'R1-072-minimize-resets-camera-mode'
       cluster = 'R1-072 Window visibility - the state-altering half: past f=600 the SDL_WINDOWEVENT_MINIMIZED / HIDDEN handler switches the camera to the first-person controller besides deactivating rendering, so the scripted minimise at f=1500 changes recorded camera state'
       collector = 'the ''cam <mode> <name>'' line (the controller state, Spring.GetCameraState) of the gui leg''s ''#B GUIPERLEG'' blocks after f=1500 (chk3_oracle_ui.lua projectDraw), compared per-leg against the embedded baseline'
       file    = 'rts\System\SpringApp.cpp'
       # SpringApp's window-event handler (SpringApp.cpp:1147-1160) sets globalRendering->active = false on
       # SDL_WINDOWEVENT_MINIMIZED / HIDDEN and true again on RESTORED / SHOWN; nothing else is touched. The
       # build also switches the camera mode to 0 (fps) in the minimised branch past f=600. gui binary only:
       # headless legs have no window. Checker additions (7 Sep 2026): chk3_oracle_ui.lua prints
       # 'chkora:minimize' and calls Spring.SetWindowMinimized() at f=1500; chk3-run.ps1 shows the window
       # again (SW_SHOWNOACTIVATE) when it sees the marker in the gui console, wall-clock timed on purpose.
       find    = '					globalRendering->active = false;'
       repl    = '					globalRendering->active = false; if (gs->frameNum > 600) camHandler->SetCameraMode(0);'
       # MEASURED 7 Sep 2026 (after the draw-path redo of the camera records: the checkpoint 'cam' line now
       # carries the controller state only), -Mode check -GuiExe spring-broken.exe (stock headless legs),
       # runs-v3/20260907-122042-check vs control runs-v3/20260907-120956-check: the gui leg's '#B GUIPERLEG
       # 12240', '12480', '12720' and '12960' differ - 'cam 3 rot' reads 'cam 0 fps' after the scripted f=12000
       # minimise - and '13200' is identical again (the scripted f=12961 pick camera). h1, h4, h32, sv, hc, c1,
       # c2 PASS; measure.py: all synced blocks identical. Wrapper "gui: FAIL - block 'chk_results_ui|#B
       # GUIPERLEG 12240' differs [4 differ, 0 missing, 0 extra of 1779; by stream: chk_results_ui=4] kinds:
       # chk_results_ui[cam=8]", 'OVERALL: FAIL [136.6s wall]', exit 1. (First measurement with the applied
       # position and direction in the line: runs-v3/20260907-055851-check, 3 blocks, the same kind.)
       needsFullMatrix = $true   # detects on another leg than h1 or between legs; the sweep runs -Mode check for it
       # RE-MEASURED 7 Sep 2026 on the 4800-frame timeline (END 13200 -> 4800, the late window moved to f=4560): runs-v3/20260907-191336-check vs control runs-v3/20260907-185930-check: the minimise now at f=1500; the gui leg's 'cam' line reads 'cam 0 fps' instead of 'cam 3 rot' in the 13 checkpoint blocks from GUIPERLEG 1680 to 4560 (kinds cam=26), '4800' identical again (the f=4561 pick camera); wall 95.5 s.
       expectedKinds = @('cam')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'the scripted minimise switches the camera to the fps controller: ''cam 0 fps'' at GUIPERLEG 12240-12960 where the control reads ''cam 3 rot''' },
