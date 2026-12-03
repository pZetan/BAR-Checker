    @{ name    = 'R1-015-pick-ray-ground-only'
       cluster = 'R1-015 Cursor pick - the missed-unit half: TraceRay::GuiTraceRay returns the ground distance before the unit and feature intersection loop, so every pick degrades to a ground hit'
       collector = 'the ''pick <px> <py> <kind> ...'' lines of the ''#B GUIPERLEG pick'' block (Spring.TraceScreenRay on a fixed 5 x 5 view grid under the f=4561 overhead camera, chk3_oracle_ui.lua runPick on the draw path), compared per-leg against the embedded baseline'
       file    = 'rts\Game\TraceRay.cpp'
       # TraceRay::GuiTraceRay (TraceRay.cpp:371) is the pick used by clicks and by Spring.TraceScreenRay
       # (LuaUnsyncedRead.cpp:3165); `if (groundOnly) return minRayLength;` (:404) returns before the unit and
       # feature loop. The build takes that early return always (no gs in this translation unit, so the fault
       # is guard-free; the function is unsynced-only and every pick before f=600 is a record, not an input).
       # Checker additions (chk3_oracle_ui.lua, 7 Sep 2026, redone on the draw path the same day): at
       # f=4561 the overhead camera is put 400 elmos above the late Gaia jammer's spot (chk3_oracle.lua
       # 'late-jammer', created at f=4560; the map's feature column is there too - measured 83 features and
       # no other unit in x < 1200, z 9800-11000 from f=4560 to END) and runPick takes the 5 x 5 grid once,
       # from widget:Update, once the applied camera has settled; everything under it is the same at every
       # frame from 4561 to END. The headless legs' grids read their 8 x 8 view.
       # DRAW PATH (7 Sep 2026): the camera Spring.TraceScreenRay and CMouseHandler's box use is updated
       # only in CGame::UpdateUnsynced (Game.cpp:1211, from CGame::Draw :1436), and widget:Update runs later
       # in that same UpdateUnsynced (Game.cpp:1409). A GameFrame read of the applied camera N frames after
       # Spring.SetCameraState assumed a draw in between - measured under a loaded sweep: none had, and the
       # record differed. The records now run from widget:Update on the second Update at which the applied
       # position and direction equal the previous Update's, over content identical at every sim frame the
       # Update can land on, so they depend on the draw path having run, never on when.
       find    = '	if (groundOnly)' + [char]10 + '		return minRayLength;'
       repl    = '	if (true)' + [char]10 + '		return minRayLength;'
       # MEASURED 7 Sep 2026 (draw-path redo), -Mode quick -HeadlessExe spring-broken-headless.exe,
       # runs-v3/20260907-121305-quick vs control runs-v3/20260907-120956-check: only '#B GUIPERLEG pick'
       # differs - the five h1 samples that hit the jammer or a feature in the control ('pick 4 4 unit 30690',
       # 'pick 5 1 feature 5068', 'pick 5 2 feature 16992', 'pick 6 1 feature 19138', ...) read the ground
       # point under the same pixel ('pick 4 4 ground 0000c043 82128d43 1e462146', ...); the 20 ground
       # samples and every other block are identical; measure.py: all synced blocks identical. Wrapper
       # "QUICK (incomplete): FAIL - block 'chk_results_ui|#B GUIPERLEG pick' differs [1 differ, 0 missing,
       # 0 extra of 1781; by stream: chk_results_ui=1] kinds: chk_results_ui[pick=10]", exit 1. (First
       # design, per-checkpoint grids with a GameFrame camera read: runs-v3/20260907-055231-quick, the same
       # kind; retired because its camera read was draw-timed.)
       # RE-MEASURED 7 Sep 2026 on the 4800-frame timeline (END 13200 -> 4800, the late window moved to f=4560): runs-v3/20260907-190548-quick vs control runs-v3/20260907-185930-check: the pick camera now at f=4561; only '#B GUIPERLEG pick' differs (kinds pick=10); wall 77 s.
       expectedKinds = @('pick')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'every unit or feature pick of the grid degrades to a ground hit (5 samples on h1; 10 lines differ)' },
