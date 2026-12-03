    @{ name    = 'R1-055-path-last-node-dropped'
       cluster = 'R1-055 Unsynced path requests - the node-list half: every path handed back to LuaUI is one node short, so the recorded node count and last node of the widget''s fixed requests differ'
       collector = 'the ''path <n> <nodes> <last x y z>'' lines in every ''#B GUIPERLEG'' block (two fixed requests from projectDraw, objects dropped and collectgarbage forced), compared per-leg against the embedded baseline'
       file    = 'rts\Lua\LuaPathFinder.cpp'
       # LuaPathFinder::PushPathNodes (LuaPathFinder.cpp:76) copies the path manager's waypoints into the
       # Lua table GetPathWayPoints returns. The build copies one node fewer whenever there are two or
       # more. Guard-free on purpose: this TU has no gs, and the only caller on this content is the
       # widget's own requests (measured: no gadget or stock widget calls RequestPath or GetPathWayPoints;
       # the single grep hit in BAR.sdd is a profiler label). A first build that doubled the requested
       # goal radius (R1-055-requestpath-radius-doubled) was inert: the radius does not change the node
       # list for these requests, see its FAILED-ATTEMPT.md.
       find    = '	const int pointCount = points.size();'
       repl    = '	const int pointCount = (points.size() > 1) ? (int)(points.size() - 1) : (int)points.size();'
       # MEASURED 6 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260906-060422-quick
       # vs control runs-v3/20260906-055535-check: at the two late checkpoints that carry the record the
       # control's 'path 1 12 8350.000000000 0.000000000 1750.000000000' reads 'path 1 11 8320.000000000
       # 0.000000000 1733.670898438' in the run and 'path 2 31 8400.000000000 0.000000000 3750.000000000'
       # reads 'path 2 30 8320.000000000 0.000000000 3712.000000000' (one node fewer, the last node no
       # longer the goal); exactly the GUIPERLEG 12960 and 13200 blocks differ, every other block identical;
       # wrapper "QUICK (incomplete): FAIL - block 'chk_results_ui|#B GUIPERLEG 12960' differs [2 differ, 0
       # missing, 0 extra of 1658; by stream: chk_results_ui=2] kinds: chk_results_ui[path=8]", exit 1. (An
       # earlier measurement with the requests at every checkpoint, runs-v3/20260906-045857-quick, showed
       # the same node-list change in all 56 GUIPERLEG blocks; that content was withdrawn because the
       # requests perturbed the synced game, see chk3_oracle_ui.lua.)
       # RE-MEASURED 7 Sep 2026 on the 4800-frame timeline (END 13200 -> 4800, the late window moved to f=4560): runs-v3/20260907-190738-quick vs control runs-v3/20260907-185930-check: the path requests now from f=4560; '#B GUIPERLEG 4560' and '4800' differ (kinds path=8); wall 78.1 s.
       expectedKinds = @('path')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'unsynced path node lists one node short: the ''path'' node counts drop by one and the last node is no longer the goal, from GUIPERLEG 0 on' },
