    @{ name    = 'O082-group-handler-quarter-cadence'
       cluster = 'O082 - waitCommandsAI / uiGroupHandlers / FPSUnitController / TeamHighlight moved off SimFrame; the group handler dispatch cadence changes'
       collector = 'EVNET GroupChanged deliveries (order-normalised, content-and-count) vs embedded baseline; the L-stream grp membership records are unchanged by design'
       file    = 'rts\Game\UI\Groups\GroupHandler.cpp'
       find    = "void CGroupHandler::Update()`n{`n`tRECOIL_DETAILED_TRACY_ZONE;"
       repl    = "void CGroupHandler::Update()`n{`n`tRECOIL_DETAILED_TRACY_ZONE;`n`tstatic int chkSkipCounter = 0; if ((++chkSkipCounter & 3) != 0) return;"
       # CGroupHandler::Update is called once per sim frame from CGame::SimFrame
       # (Game.cpp:1735-1736), inside the block commented 'everything here is
       # unsynced and should ideally moved to Game::Update()' - the O082 move.
       # The fault runs the dispatch on every fourth call only. Pending ids live in
       # a std::vector filled by spring::VectorInsertUnique (GroupHandler.cpp:287)
       # and swapped out at dispatch (:65), so a churn tick and another change to
       # the same group (a factory birth inheriting the group, Factory.cpp:263; a
       # death) inside one four-frame window collapse into ONE GroupChanged.
       # BUILD NOTE: build-one.ps1's restore failed ('user-mapped section open');
       # the source was restored from this .orig by hand AND re-touched (21:29:45),
       # verified byte-identical, before any later build.
       # MEASURED 2 Sep 2026: exit 1, 4 of 1653 blocks, all EVNET: '#B EVNET 480'
       # 14 ctl vs 13 brk (one GroupChanged 2 lost), '#B EVNET 720' 19 vs 15,
       # '#B EVNET 780' 16 vs 15 (the C2 birth's GroupChanged 0 collapses into the
       # churn tick's), '#B EVNET 1020' 6 vs 3; 195 vs 186 GroupChanged deliveries
       # over the run; every S, U, L and grp block identical; all ph lines ok.
       # (control baseline-v3 of runs-v3/20260902-203636-check vs broken runs-v3/20260902-212945-quick)
       expectedKinds = @('GroupChanged')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'GroupChanged deliveries collapse; EVNET counts drop while membership records stay' },
