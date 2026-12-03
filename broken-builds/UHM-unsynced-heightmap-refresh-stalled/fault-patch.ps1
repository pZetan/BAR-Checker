    @{ name    = 'UHM-unsynced-heightmap-refresh-stalled'
       cluster = 'census housekeeping 4 Sep 2026 - unsynced heightmap readback (uhm) on the headless legs'
       collector = "raw uhm lines (16x16 grid of Spring.GetGroundHeight read by the UNSYNCED handle) in the #B PERLEG blocks of chk_results.txt vs this leg's own embedded baseline; the synced hm grid in the S stream is the reference and must not move"
       file    = 'rts\Map\ReadMap.cpp'
       find    = "	const int N = static_cast<int>(std::min(MAX_UHM_RECTS_PER_FRAME, unsyncedHeightMapUpdates.size()));"
       repl    = "	const int N = (gs->frameNum > 600) ? 0 : static_cast<int>(std::min(MAX_UHM_RECTS_PER_FRAME, unsyncedHeightMapUpdates.size()));"
       # CReadMap::UpdateDraw (ReadMap.cpp:492-516) drains the queue of changed synced
       # heightmap rectangles into the unsynced corner heightmap; past f=600 the fault drains
       # none, so the grid the unsynced Lua handle reads (Ground.cpp:467-471,
       # GetSharedCornerHeightMap(false)) freezes while the synced grid keeps changing.
       # The drain is called only from CWorldDrawer::Update (WorldDrawer.cpp:211) via
       # CGame::Draw -> UpdateUnsynced (Game.cpp:1433-1436, :1418), once per main-loop
       # iteration after ClientReadNet (Game.cpp:1178) has issued the queued SimFrames;
       # the pushes are LOS-gated (ReadMap.cpp:542 initial, :797 via UpdateLOS :875).
       # CONTENT: projectPerLeg (chk3_oracle.lua:1310) samples the unsynced grid every 60
       # frames on h1/h4/h32 (wrapper stages ChkHeadlessLeg = 1), never on the gui leg.
       # Baseline: uhm differs from the synced hm at the 16 checkpoints 60..960 (changes
       # outside the local player's LOS) and agrees from 1020 on (full view after f=961).
       # MEASURED 4 Sep 2026: wrapper FAIL exit 1; 204 of 1653 blocks differ, all of them
       # '#B PERLEG 1020'..'#B PERLEG 13200', kinds uhm only (408 lines); the broken grid
       # equals the baseline's f=600 grid at every checkpoint from 60 on; 3 of 256 grid
       # points differ at 1020; the synced hm lines are identical. A first attempt that
       # counted non-empty drain calls (stall after 600 calls) never fired - 1653 blocks
       # identical - because the queue is non-empty far fewer than 600 times per run.
       # (control baseline-v3 of runs-v3/20260904-202604-baseline, checked by
       # runs-v3/20260904-202807-check, vs broken runs-v3/20260904-203842-quick)
       expectedKinds = @('uhm')   # record kinds this build must move (sweep signature)
       sigName = 'the unsynced heightmap stops tracking the synced one: the uhm grid freezes from checkpoint 1020' },
