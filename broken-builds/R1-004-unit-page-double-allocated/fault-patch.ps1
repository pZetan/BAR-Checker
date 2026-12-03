    @{ name    = 'R1-004-unit-page-double-allocated'
       cluster = 'R1-004 Unit and feature storage reused while still referenced under the run''s ordinary churn - manifestation 3: two live objects on one page. The allocation path hands a page that still holds a live unit to a second unit (placement-new over the live object), so the two ids share one page and the synced projections carry the corruption until the sim dereferences the shared page'
       collector = "the synced projection blocks (chk3_oracle.lua projectSynced 'u' records from GetAllUnits over the active-unit list, and the same 'u' records in projectUnsynced) compared by the wrapper against the embedded baseline, then the wrapper's exit-code arm (FAIL-EXIT) and stream-completeness arm (short output = FAIL) when the sim dereferences the shared page"
       file    = 'rts\Sim\Units\UnitHandler.cpp'
       # The alloc path itself (CUnitHandler::NewUnit, plain-CUnit branch, reached from
       # UnitLoader.cpp:106 for every mobile non-builder unit). Past f=600, the 42nd
       # plain-CUnit allocation of a sim frame is placed on the page of the previous
       # plain-CUnit allocation when that page still holds a live unit (units[id] still
       # resolves to it). Only the f=960 'recycle' wave has more than 40 such
       # allocations in one frame after the churn's 40 (chk3_oracle.lua:1084
       # spawnRole bots x30 first), so the alias lands on two wave bots: the second
       # wave bot is constructed over the first one's page. gs and unitHandler resolve
       # in this TU. NDEBUG is defined for RelWithDebInfo (CMakeCache.txt:320), so the
       # CUnit ctor's alloced(this) assert is compiled out, as in the shipped build.
       find    = '	return (unitMemPool.alloc<CUnit>());'
       repl    = '	{ static CUnit* r4p = nullptr; static int r4f = -1, r4n = 0; r4n = (gs->frameNum == r4f) ? (r4n + 1) : 1; r4f = gs->frameNum; if (gs->frameNum > 600 && r4n == 42 && r4p != nullptr && unitHandler.GetUnit(r4p->id) == r4p) return (new (r4p) CUnit()); return (r4p = unitMemPool.alloc<CUnit>()); }'
       # MEASURED 5 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe,
       # runs-v3/20260905-105007-quick vs control runs-v3/20260905-104634-check
       # (headless exe built immediately before the run, symbols current):
       # S 660, 720, 780, 840, 900 identical; first divergent block '#B S 960' (the
       # checkpoint written after the recycle phase in the same GameFrame): the first
       # wave bot's line 'u 16590 182 0 0 7487.000000000 62.754417419 1061.000000000 ...'
       # is absent and the second wave bot's line 'u 10488 182 0 0 7584.000000000
       # 61.703739166 1122.000000000 ...' appears twice (the active-unit list holds the
       # shared page twice, both entries reporting the last-assigned id); '#B U 960'
       # shows the same two-line change; the 't 0' record is unchanged (251 units:
       # both AddUnit calls happened in both runs). One frame later the sim
       # dereferences the shared page: '[f=0000961] Error: Exception: Access violation
       # (0xc0000005)' at GroundMoveType.cpp:3372 CGroundMoveType::UpdatePos lambda <-
       # :3389 UpdatePos <- :2563 HandleObjectCollisions <- ThreadPool.h:772 for_mt <-
       # GroundMoveSystem.cpp:110 GroundMoveSystem::Update <- UnitHandler.cpp:447
       # CUnitHandler::Update <- Game.cpp:1771 CGame::SimFrame <- NetCommands.cpp:624
       # CGame::ClientReadNet (trace line numbers); the engine tears down, the gadget's
       # Shutdown writes '#B SHUTDOWN 0' after '#B SYNCB 960', and the process exits
       # -1073741819. Stream: h1-chk_results.txt 77 '#B' blocks vs 843 in the control,
       # h1-chk_results_ui.txt 63 vs 779; measure.py: SYNCED-FILE S=205 U=205 SD=52
       # UD=52 PERLEG=204 SYNCB=51 END=1, UI-FILE EV=204 EVNET=204 L=205 LD=52
       # GUIPERLEG=51 EVPERLEG=2 UISHUTDOWN=1 (960 differs, the rest missing).
       # Wrapper: '[h1] FAIL-EXIT(-1073741819)  exit=-1073741819  dumps=1',
       # 'QUICK RESULT: FAIL-EXIT(-1073741819)', exit 1.
       # No expectedKinds: a FAIL-EXIT verdict carries no 'kinds:' part (as PROCDEATH).
       sigName = 'two live units on one page: S/U 960 lose the victim id and double the aliaser id, then the sim dies on the shared page at f=961 (FAIL-EXIT)' },
