    @{ name    = 'N3-001-setup-delivery-drops-ai-section'
       cluster = 'N3-001 Setup delivery - the server delivers the setup script with one section silently dropped (the second AI), so the client reconstructs a different initial world'
       collector = 'the S ''ai'' lines (projectAI, per-team controller presence at the f <= 540 checkpoints), the frame-0/60 S/U ''u'' lines and the ''#B AI'' blocks, compared by the wrapper against the embedded baseline'
       file    = 'rts\Net\GameServer.cpp'
       # CGameServer::StripGameSetupText re-serialises the parsed setup (section names lowercased by
       # TdfParser) and hands it to GameData (GameServer.cpp:358); the client loads exactly that text
       # (PreGame.cpp:585 LoadReceivedScript). The fault erases the [ai1] section from the delivered
       # text, so team 2's AI is never created on the client. Load-time, guard-free. A first attempt
       # searched for '[AI1]' and matched nothing (the printed names are lowercase): 1654 blocks
       # identical, runs-v3/20260905-222859-quick; the retained line searches the lowercase name.
       find    = '	gameData->SetSetupText(strbuf.str());'
       repl    = '	{ std::string chkS = strbuf.str(); size_t chkP = chkS.find("[ai1]"); if (chkP == std::string::npos) chkP = chkS.find("[AI1]"); const size_t chkE = (chkP == std::string::npos) ? chkP : chkS.find(''}'', chkP); gameData->SetSetupText((chkE == std::string::npos) ? chkS : chkS.erase(chkP, chkE + 1 - chkP)); }'
       # MEASURED 5 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260905-223444-quick
       # vs control runs-v3/20260905-104634-check: '#B AI 0' differs - 'ai 2 1' -> 'ai 2 0' (team 2 has
       # no controller; the console shows 2 'took over control of team' lines vs 3); '#B S 60' differs
       # in 3 lines (team 2's opening units, e.g. 'u 8177 52 2 2 3194.566 ...' -> '... 3200.000 ...');
       # 1105 of 1654 blocks differ, 0 missing; kinds ai=12 u=121870. Wrapper "QUICK (incomplete):
       # FAIL - block 'chk_results_ui|#B EV 300' differs", exit 1.
       expectedKinds = @('ai', 'u')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'the delivered setup lost its second AI section: ai 2 reads 0 at every AI block and team 2 opens differently from S 60' },
