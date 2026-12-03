    @{ name    = 'R1-023-reload-keeps-synced-globals'
       cluster = 'R1-023 In-process reload - the surviving-globals half: SpringApp::Reload skips CGlobalSynced::ResetState, so the second game in the same process starts with the first game''s frame counter and synced globals'
       collector = 'the second game''s blocks of every stream (''#B S 60 ##2'' and so on, the wrapper''s names for repeated blocks) on every leg that reloads (h1, h4, h32, gui), compared per-leg against the embedded baseline and across legs'
       file    = 'rts\System\SpringApp.cpp'
       # SpringApp::Reload (SpringApp.cpp:749) tears the first game down and resets the global state before
       # starting the second game from the script Lua handed over: gu->ResetState(), gs->ResetState() (the frame
       # counter, speed and pause state, the synced RNG), gameSetup->ResetState(), the profiler and modInfo. The
       # build skips the synced reset (`if (gs->frameNum < 0)`, never true after a game). Checker additions
       # (7 Sep 2026): the oracle gadget's unsynced half ends a fresh, non-replay, non-loaded first game with
       # Spring.Reload of 'chk3-startscript-second.txt' (the same script with chk_second = 1, written into every
       # leg's write dir by chk3-run.ps1 Init-LegDir), the oracles read END_FRAME = 660 from that modoption, the
       # gadget does not delete the results file for the second game, the wrapper projects every demo into the
       # NET view and replays the first one.
       find    = '	gs->ResetState();' + [char]10 + ''
       repl    = '	if (gs->frameNum < 0) gs->ResetState();' + [char]10 + ''
       # MEASURED 7 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260907-075615-quick vs
       # control runs-v3/20260907-074654-check (h1 PASS there, 1780 blocks): the reload itself happens (h1 console
       # '[ReloadOrRestart]' and '[SpringApp::Reload][1]' at f=13200) but the second game's first console lines carry
       # f=0013201 (54 lines) and no line of it carries f=0..660 - CGlobalSynced::ResetState was skipped, the frame
       # counter continued from the first game, the oracles' checkpoints (f % 60 == 0 and f <= 660) never fired and
       # the UI oracle's backstop (f > END_FRAME + 30) quit the game at its first frame. Wrapper "QUICK
       # (incomplete): FAIL - MISSING block 'chk_results_ui|#B EV 0 ##2' (short output = FAIL) [6 differ, 103
       # missing, 0 extra of 1780; by stream: chk_results=56 chk_results_ui=43 net=9 diagerr=1] kinds:
       # chk_results[f=115838 pc=14788 u=12830 fori=9838 act=6415 ori=6415 wpn=2744 cmd=2358 p=2060 ulife=1343
       # mt=1258 grp=1242 t=312 ally=156 los=156 tbo=108 ai=89 rp=84 ph=60 w=24 umf=15 cfg=12 hm=12 hmt=12 q=12 sel=12
       # seldefs=12 selids=12 seltally=12 uhm=12 uhmt=12 syncb=3 end=1] chk_results_ui[pc=5142 u=4226
       # FeatureCreated=1681 UnitCmdDone=1188 UnitCreated=1006 UnitFinished=1004 UnitEnteredWater=845
       # UnitDestroyed=839 UnitIdle=798 cmd=436 FeatureDestroyed=391 UnitEnteredLos=294 ids=265 UnitEnteredRadar=263
       # UnitLeftLos=164 UnitLeftRadar=133 GroupChanged=128 pick=75 UnitDamaged/64=54 UnitCommand/64=47 grp=28
       # UnitEnteredAir=26 RecvLuaMsg=20 gs=12 sel=12 selcount=12 selsorted=12 TeamDied=11 UnitLeftAir=10 UnitStunned=7
       # UnitTaken=6 UnitGiven=5 UnitLoaded=3 cam=3 GamePaused=2 StockpileChanged=2 UnitCloaked=2 Console=1
       # PlayerChanged=1 TeamChanged=1 UnitDecloaked=1 UnitUnloaded=1 WidgetInit=1 XCall=1] diagerr[err=7]
       # net[syncecho=11 AI_STATE_CHANGED=2 GAME_FRAME_PROGRESS=2 KEYFRAME=2 SYNCRESPONSE=2 CHAT=1 PAUSE=1 USER_SPEED=1
       # id53=1]", exit 1 (128 s with the build's own run). measure.py: 'SYNCED-FILE differing blocks: AI=10 END=1
       # PERLEG=12 S=12 SD=3 SYNCB=3 U=12 UD=3' - exactly the second game's synced blocks. The first game's 1671
       # blocks are identical to the control's.
       # 7 Sep 2026: 'pick' dropped from the list - the pick grid became a single draw-path block at f=12961
       # (R1-015 redo), so the second game's blocks no longer carry pick lines; re-measured in the sweep of
       # 7 Sep 2026 (control runs-v3/20260907-120956-check): the same FAIL line without the pick kind.
       expectedKinds = @('f', 'pc', 'u', 'fori', 'act', 'ori', 'wpn', 'cmd', 'p', 'ulife', 'mt', 'grp', 't', 'ally', 'los', 'tbo', 'ai', 'rp', 'ph', 'w', 'umf', 'cfg', 'hm', 'hmt', 'q', 'sel', 'seldefs', 'selids', 'seltally', 'uhm', 'uhmt', 'syncb', 'end', 'FeatureCreated', 'UnitCmdDone', 'UnitCreated', 'UnitFinished', 'UnitDestroyed', 'UnitIdle', 'FeatureDestroyed', 'UnitEnteredLos', 'ids', 'UnitEnteredRadar', 'UnitLeftLos', 'UnitLeftRadar', 'GroupChanged', 'UnitDamaged/64', 'UnitCommand/64', 'UnitEnteredAir', 'RecvLuaMsg', 'gs', 'selcount', 'selsorted', 'TeamDied', 'UnitLeftAir', 'UnitStunned', 'UnitTaken', 'UnitGiven', 'UnitLoaded', 'cam', 'GamePaused', 'StockpileChanged', 'UnitCloaked', 'Console', 'PlayerChanged', 'UnitDecloaked', 'UnitUnloaded', 'WidgetInit', 'XCall', 'err', 'syncecho', 'AI_STATE_CHANGED', 'GAME_FRAME_PROGRESS', 'KEYFRAME', 'SYNCRESPONSE', 'CHAT', 'PAUSE', 'USER_SPEED')   # record kinds this build must move, copied from the FAIL line's kinds: part   # 1 Oct 2026 (ruling 37): UnitEnteredWater, TeamChanged, id53 trimmed - unmoved today, side effects of 8 Sep (restored_cause.txt); the case's own record moves (logs/reprove)
       sigName = 'the second game starts at frame 13201 instead of 0 (gs not reset), the UI oracle''s END+30 backstop quits it at once, and the second game''s 103 ''##2'' blocks are missing from every stream (6 more differ)' },
