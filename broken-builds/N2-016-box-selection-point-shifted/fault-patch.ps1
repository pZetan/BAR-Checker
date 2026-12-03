    @{ name    = 'N2-016-box-selection-point-shifted'
       cluster = 'N2-016 Drag-box selection - the membership half: past f=600 HandleUnitBoxSelection tests each unit at midPos + 512 elmos along its front direction instead of midPos, so the units under the scripted box are omitted'
       collector = 'the ''boxA'' / ''boxB'' lines of the ''#B GUIPERLEG box'' block (the selection CMouseHandler::MouseRelease -> HandleUnitBoxSelection produced from an emulated press/move/release, chk3_oracle_ui.lua runBox on the draw path), compared per-leg against the embedded baseline'
       file    = 'rts\Game\SelectedUnitsHandler.cpp'
       # CSelectedUnitsHandler::HandleUnitBoxSelection (SelectedUnitsHandler.cpp:288) tests `float4(u->midPos, 1)`
       # against the four box planes (:310-319) for every selectable team's units. The build tests a point 512
       # elmos in front of the unit past f=600 (the cluster under the box faces +z and the box is about 250
       # elmos tall, so every unit's test point leaves it). Checker additions (7 Sep 2026, redone on the draw
       # path the same day): chk3_oracle.lua 'box-gaia-group' creates six stationary Gaia solars at f=960
       # around (3072, 10900), a pocket that holds no unit at any checkpoint of the whole baseline and no map
       # feature (measured); the overhead camera 400 elmos above them is the f=1000 entry of R1-073's mode
       # schedule (modes 4, 1, 3), so nothing is restored on a draw-timed frame; chk3_oracle_ui.lua queues
       # the box at f=1021 (after team 0's death at S 1020, so the local player spectates with full select)
       # and runBox runs it from widget:Update: two drags from the view centre (55 %, 55 %) towards (5 %, 10 %)
       # and (5 %, 90 %) through debug.emulateMouseMove / Press / Release (rts/Lua/LuaDebugExtra.cpp ->
       # MouseHandler.cpp:308-327 -> :594), each with its ground rectangle and the raw units inside it as
       # companions, the selection put back afterwards. Before f=1200 the world takes the press; after the
       # GameOver BAR's awards overlay owns every press (measured with a diagnostic build), which is why the
       # box is not in the late corner. The headless legs' 8 x 8 view selects nothing by construction.
       # DRAW PATH (7 Sep 2026): the camera Spring.TraceScreenRay and CMouseHandler's box use is updated
       # only in CGame::UpdateUnsynced (Game.cpp:1211, from CGame::Draw :1436), and widget:Update runs later
       # in that same UpdateUnsynced (Game.cpp:1409). A GameFrame read of the applied camera N frames after
       # Spring.SetCameraState assumed a draw in between - measured under a loaded sweep: none had, and the
       # record differed. The records now run from widget:Update on the second Update at which the applied
       # position and direction equal the previous Update's, over content identical at every sim frame the
       # Update can land on, so they depend on the draw path having run, never on when.
       find    = '			const float4 vec(u->midPos, 1.0f);'
       repl    = '			const float4 vec(u->midPos + u->frontdir * ((gs->frameNum > 600) ? 512.0f : 0.0f), 1.0f);'
       # MEASURED 7 Sep 2026 (draw-path redo), -Mode check -GuiExe spring-broken.exe (stock headless legs),
       # runs-v3/20260907-121743-check vs control runs-v3/20260907-120956-check: only the gui leg's
       # '#B GUIPERLEG box' block differs - 'boxA 28595,30919' -> 'boxA none' and 'boxB 3368,18305' -> 'boxB
       # none' (every solar's shifted test point leaves its box) while the companion 'boxArect' / 'boxBrect'
       # / 'boxAunits' / 'boxBunits' lines are identical (the box geometry and the units under it did not
       # move, only the engine's test point did). h1, h4, h32, sv, hc, c1, c2 PASS (the headless boxes read
       # 'none' by construction); measure.py: all synced blocks identical. Wrapper "gui: FAIL - block
       # 'chk_results_ui|#B GUIPERLEG box' differs [1 differ, 0 missing, 0 extra of 1779; by stream:
       # chk_results_ui=1] kinds: chk_results_ui[boxA=2 boxB=2]", 'OVERALL: FAIL [136.2s wall]', exit 1.
       # (First design, GameFrame f=990 over team 1's standing army: runs-v3/20260907-054911-check, the same
       # kinds; retired because its camera read was draw-timed.)
       needsFullMatrix = $true   # detects on another leg than h1 or between legs; the sweep runs -Mode check for it
       expectedKinds = @('boxA', 'boxB')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'both drag boxes over the Gaia solar group select nothing: boxA 28595,30919 -> none, boxB 3368,18305 -> none, companions identical' },
