    @{ name    = 'R1-004-feature-draw-container-keeps-freed-page'
       cluster = 'R1-004 Unit and feature storage reused while still referenced under the run''s ordinary churn - manifestation 1/2 for features: the feature release path frees the feature''s page while the draw containers still reference it (the RenderFeatureDestroyed hand-off that empties them is lost), so the engine''s own draw-container walk dereferences freed pages on every leg, the rendered one included. Feature destruction had no proving build before this one'
       collector = "the wrapper's exit-code arm (FAIL-EXIT) and stream-completeness arm (short output = FAIL): the reader is the engine's own per-update draw-container walk (CFeatureDrawerData::Update from CWorldDrawer::Update <- CGame::UpdateUnsynced <- CGame::Draw, run on every leg, headless included) and the gui leg's draw; nothing in the checker reads draw state"
       file    = 'rts\Sim\Features\FeatureHandler.cpp'
       # The feature release path itself: CFeatureHandler::UpdateFeature's delete branch
       # (FeatureHandler.cpp:236-256, reached for every feature CFeatureHandler::
       # DeleteFeature (:149) marked deleteMe - combat wrecks reclaimed or destroyed,
       # Lua DestroyFeature) calls eventHandler.RenderFeatureDestroyed(feature) (:242)
       # so CFeatureDrawerData::RenderFeatureDestroyed -> DelObject drops the pointer
       # from unsortedObjects and the per-model bins, then FeatureDestroyed, then
       # featureMemPool.free (:253) runs ~CFeature (Feature.cpp:90) and zeroes the page
       # (StaticMemPool::freeMem). Past f=600 the hand-off is skipped, so every deleted
       # feature's page is freed and handed out again while the draw containers still
       # hold the old pointer. RenderFeatureDestroyed has NO Lua callin (grep -rn
       # RenderFeatureDestroyed engine-src/rts/Lua: 0 matches); its only other engine
       # client is GroundDecalHandler.cpp:1746. gs resolves in this TU
       # (FeatureHandler.cpp:202 uses it).
       find    = '		eventHandler.RenderFeatureDestroyed(feature);'
       repl    = '		if (gs->frameNum <= 600) eventHandler.RenderFeatureDestroyed(feature);'
       # MEASURED 5 Sep 2026 against control runs-v3/20260905-104634-check.
       # Quick, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260905-110841-quick
       # (exe built immediately before, symbols current): S 600 identical to the control;
       # '[f=0000602] Error: Exception: Access violation (0xc0000005)' at
       # FeatureDrawerData.cpp:139 CFeatureDrawerData::UpdateObjectDrawFlags <-
       # ModelDrawerData.h CModelDrawerDataBase<CFeature>::UpdateCommon <-
       # FeatureDrawerData.cpp:94 CFeatureDrawerData::Update <- FeatureDrawer.cpp:150
       # CFeatureDrawerBase::Update <- WorldDrawer.cpp:223 CWorldDrawer::Update <-
       # Game.cpp:1419 CGame::UpdateUnsynced <- Game.cpp:1436 CGame::Draw (trace line
       # numbers) - the first feature deleted past f=600, two frames after the guard
       # opens; the stream ends at '#B PERLEG 600' + '#B SHUTDOWN 0' (h1-chk_results.txt
       # 53 '#B' blocks vs 843, h1-chk_results_ui.txt 41 vs 779); measure.py SYNCED-FILE
       # S=210 U=210 SD=53 UD=53 PERLEG=210 SYNCB=53 END=1, UI-FILE EV=210 EVNET=210
       # L=210 LD=53 GUIPERLEG=53 EVPERLEG=2 UISHUTDOWN=1 (all missing after 600).
       # Wrapper: '[h1] FAIL-EXIT(-1003)  exit=-1003  dumps=0', 'QUICK RESULT:
       # FAIL-EXIT(-1003)', exit 1.
       # Full matrix, both binaries (-Mode check -HeadlessExe spring-broken-headless.exe
       # -GuiExe spring-broken.exe), runs-v3/20260905-110926-check: '[h1] FAIL-EXIT(-1003)',
       # '[h4] FAIL-EXIT(-1003)', '[h32] FAIL-EXIT(-1073741819)', '[gui] FAIL-EXIT(-1073741819)';
       # crash frames h1 602, h4 610, h32 615, gui 616 (the walk is unsynced-timed and, with
       # more workers, runs inside for_mt_chunk on a pool thread: gui symbolized at
       # FeatureDrawerData.cpp:139 UpdateObjectDrawFlags <- UpdateCommon <- ThreadPool.h:899
       # for_mt_chunk lambda <- ThreadPool.cpp:215 ThreadPool::DoTask, hence the raw
       # 0xC0000005 exit code instead of -1003 and no modal box); streams end at
       # '#B PERLEG 600' (53/41, 53/41, 52/39, 52/39 blocks); 'OVERALL: FAIL' in 28.6 s
       # wall, exit 1. Retained with both binaries; the sweep's headless branch (quick)
       # detects it on h1 alone.
       # No expectedKinds: a FAIL-EXIT verdict carries no 'kinds:' part (as PROCDEATH).
       sigName = 'freed feature pages still in the draw containers: the engine''s own container walk dies on every leg at the first deletion past f=600 (FAIL-EXIT), rendered leg included' },
