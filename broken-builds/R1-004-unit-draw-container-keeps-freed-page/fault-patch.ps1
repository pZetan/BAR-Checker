    @{ name    = 'R1-004-unit-draw-container-keeps-freed-page'
       cluster = 'R1-004 Unit and feature storage reused while still referenced under the run''s ordinary churn - manifestation 1/2 for units: the release path frees the unit''s page while the draw containers still reference it (the RenderUnitDestroyed hand-off that empties them is lost), so the engine''s own draw-container walk dereferences freed and reused pages on every leg, the rendered one included'
       collector = "the wrapper's exit-code arm (FAIL-EXIT) and stream-completeness arm (short output = FAIL): the reader is the engine's own per-update draw-container walk (CUnitDrawerData::Update from CWorldDrawer::Update <- CGame::UpdateUnsynced <- CGame::Draw, run on every leg, headless included) and the gui leg's draw; nothing in the checker reads draw state (chk3_oracle_ui.lua projectDraw records none, on measurement)"
       file    = 'rts\Sim\Units\UnitHandler.cpp'
       # The release path itself: CUnitHandler::DeleteUnit (UnitHandler.cpp:286) calls
       # eventHandler.RenderUnitDestroyed(delUnit) first ("while the unit is still
       # valid", :291) so CUnitDrawerData::RenderUnitDestroyed -> DelObject drops the
       # pointer from unsortedObjects and the per-model bins before unitMemPool.free
       # zeroes the page (:321). Past f=600 the hand-off is skipped: every deleted
       # unit's page is freed (memset 0, StaticMemPool::freeMem) and handed out again
       # by the churn while the draw containers still hold the old pointer. The same
       # event also reaches Lua (LuaHandle.cpp:2004): BAR's unsynced draw bookkeeping
       # (cus_gl4.lua:2196, gfx_nano_particles_gl4.lua:3719, gfx_airjets_gl4.lua:700)
       # and unit_death_animations.lua:84 stop hearing it - all draw-side containers of
       # the same hand-off; no synced record moved before the crash (S 600..960
       # identical). gs resolves in this TU.
       find    = '	eventHandler.RenderUnitDestroyed(delUnit);'
       repl    = '	if (gs->frameNum <= 600) eventHandler.RenderUnitDestroyed(delUnit);'
       # MEASURED 5 Sep 2026 against control runs-v3/20260905-104634-check.
       # Quick, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260905-105504-quick
       # (exe built immediately before, symbols current): S 600, 660, 720, 780, 840, 900,
       # 960 identical to the control (the fault is unsynced-only until it kills the
       # process); '[f=0000961] Error: Exception: Access violation (0xc0000005)' at
       # UnitDrawerData.cpp:415 CUnitDrawerData::UpdateObjectDrawFlags (the virtual
       # u->GetDrawRadius() call on a stale container entry) <- :205/:209
       # CUnitDrawerData::Update <- UnitDrawer.cpp:274 CUnitDrawerBase::Update <-
       # WorldDrawer.cpp:222 CWorldDrawer::Update <- Game.cpp:1419 CGame::UpdateUnsynced
       # <- Game.cpp:1436 CGame::Draw (trace line numbers); the stream ends at
       # '#B SYNCB 960' + '#B SHUTDOWN 0' (h1-chk_results.txt 77 '#B' blocks vs 843,
       # h1-chk_results_ui.txt 63 vs 779); measure.py SYNCED-FILE S=204 U=204 SD=51
       # UD=51 PERLEG=204 SYNCB=51 END=1, UI-FILE EV=204 EVNET=204 L=204 LD=51
       # GUIPERLEG=51 EVPERLEG=2 UISHUTDOWN=1 (all missing after 960). Wrapper:
       # '[h1] FAIL-EXIT(-1003)  exit=-1003  dumps=1', 'QUICK RESULT: FAIL-EXIT(-1003)',
       # exit 1.
       # Full matrix, both binaries (-Mode check -HeadlessExe spring-broken-headless.exe
       # -GuiExe spring-broken.exe), runs-v3/20260905-105608-check: '[h1] FAIL-EXIT(-1003)',
       # '[h4] FAIL-EXIT(-1073741819)', '[h32] FAIL-EXIT(-1073741819)', '[gui] FAIL-EXIT(-1)';
       # h1 dies at f=961, h4 at f=963, h32 at f=965 (the walk is unsynced-timed, so the
       # frame varies with the worker count; streams end at '#B SYNCB 960', 77/63, 76/61,
       # 76/61 blocks); the gui leg's last logged frame is f=892 ('[WatchDog::
       # DeregisterThread] deregistering controls for thread [main]' at t=22.5s, the
       # crash handler's modal "Spring: Unhandled exception" box), its stream ends at
       # '#B PERLEG 840' (67/53 blocks) and the wrapper's per-leg timeout kills it
       # ('[gui] TIMEOUT - killing', 615 s wall); 'OVERALL: FAIL', exit 1. Retained with
       # both binaries; the sweep's headless branch (quick) detects it on h1 alone.
       # No expectedKinds: a FAIL-EXIT verdict carries no 'kinds:' part (as PROCDEATH).
       sigName = 'freed unit pages still in the draw containers: the engine''s own container walk dies on every leg (FAIL-EXIT), rendered leg included' },
