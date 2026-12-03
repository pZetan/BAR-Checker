    @{ name    = 'R1-070-spectator-loses-full-view'
       cluster = 'R1-070 Spectating - the view half: a spectator client starts without the full view (CGlobalUnsynced::LoadFromSetup, GlobalUnsynced.cpp:113), so its LuaUI sees only its nominal team''s line of sight'
       collector = 'the client legs'' unsynced records (''#B L'' / ''LD'' / ''EV'' / ''GUIPERLEG'' blocks of chk_results_ui - the LuaUI oracle''s LOS, selection and callin records) against their own embedded baselines'
       file    = 'rts\Game\GlobalUnsynced.cpp'
       # CGlobalUnsynced::LoadFromSetup (GlobalUnsynced.cpp:95-118) sets spectating, spectatingFullView and
       # spectatingFullSelect from the setup's player entry. LuaUI's unit callins, LOS reads and the unsynced
       # position readers are filtered by the local ally team unless spectatingFullView holds (Unit.cpp:1422 the
       # error vector, the LuaHandle visibility tests behind UnitCreated / UnitEnteredLos and the L-stream reads).
       # The build clears spectatingFullView for a spectator, so the spectator clients' LuaUI records show team
       # 0's view instead of the map's. Guard-free (unsynced, set at load). hc's player is not a spectator and
       # is unaffected. The idea's ORDER half (orders and waits issued by the joined client) stays uncovered: an
       # order from a client reaches the host on a net-timed frame, the same class measured for R1-026 (two runs
       # of the same binary diverged from EV 720), so it cannot be baseline content.
       # Checker additions (7 Sep 2026, the client pair): chk3-run.ps1 runs three more headless legs - 'hc' hosts the stock script with one extra LISTED spectator (chk3-startscript-hc.txt: NumPlayers = 2, [PLAYER1] ChkClient, Spectator = 1, HostIP localhost as the host resolves it - a client dialling 127.0.0.1 was never heard); 'c1' joins it as that spectator as soon as hc's console shows its server thread running (Start-DueDependents, polled from the gui load-phase wait and the wait loop), records the shared game and quits itself at f=330 (cfg ChkQuitFrame -> chk3_oracle.lua unsynced GameFrame -> quitforce; the engine sends NETMSG_QUIT from ~CNetProtocol, NetProtocol.cpp:42); 'c2' is the same player relaunched 5 s after the wrapper saw c1 exit (past the server's one-second disconnect window, GameParticipant.cpp:52/:72 - measured: a rejoin inside it is bound as a link reconnection without game data), rejoins through BindConnection (GameServer.cpp:2977, allowed while canReconnect), receives the packet cache (:3098) and resimulates the game from frame 0 to END at its own rate. hc runs on past END until the wrapper writes 'chk3-quit.txt' into its write dir once c2 has exited (Release-FinishedHosts; the oracle polls the marker every 30 frames past END; ChkQuitFrame = 26400 is the backstop), so its server outlives c2's catch-up by construction - a server that dies first takes its unacknowledged packets with it. A client leg sends nothing to its host (chk3_oracle.lua sendToHost / CLIENT_LEG gates every console command and Lua message the unsynced half addresses to the server). The pair joins no existing leg; the 'multi' legs' NET views digest only the host's own sync responses ('#B NETPERLEG 33 p0', '#B NETSEQ 33 p0' - a client more than 300 frames behind is never sync-checked by the server, and its echoes are net-timed), keep every other bucket order-insensitive (the two clients finish loading in a net-timed order), scrub the host-only ' -> Address:' system message (the client's ephemeral port) and bound c1's frame-carrying messages at 230 (its quit frame minus the usual 100). Verdict arms: every pair leg against its own embedded baseline, Compare-Legs on the chk_results stream for c1/hc and c2/hc, and hc/h1 on every synced block but the deep ones (whose only hc/h1 difference is BAR's per-player rules param player_1_readyState, printed as information); the spectator's LuaUI sees the whole map and receives the host's unsynced messages on net-timed frames, so its unsynced records are compared per-leg only. Measured 7 Sep 2026 (runs-v3/20260907-085157-baseline, control 085451-check): all eight legs PASS, c1/hc 25, c2/hc 622 and hc/h1 566 blocks identical, 133 s wall.
       find    = '	spectatingFullView   = myPlayer->spectator;' + [char]10 + ''
       repl    = '	spectatingFullView   = false;' + [char]10 + ''
       # MEASURED 7 Sep 2026, -Mode check -HeadlessExe spring-broken-headless.exe, runs-v3/20260907-090817-check vs
       # control runs-v3/20260907-085451-check: h1, h4, h32, gui, sv and hc PASS (the host's player is not a spectator);
       # both client legs fail from their first unsynced block - "c1: FAIL - block 'chk_results_ui|#B EV 0' differs [19
       # differ, 0 missing, 0 extra of 73; by stream: chk_results_ui=14 chk_results=5] kinds: chk_results[uhm=10]
       # chk_results_ui[UnitEnteredRadar=2373 UnitEnteredLos=2328 pc=1351 u=1289 cmd=431 UnitCreated=398 UnitFinished=398
       # UnitCmdDone=366 UnitEnteredWater=223 UnitIdle=166 UnitDestroyed=151 ids=125 UnitCommand/64=66 UnitLeftLos=53
       # UnitDamaged/64=48 UnitEnteredAir=26 UnitStunned=25 UnitLeftRadar=23 UnitSeismicPing=10 UnitGiven=6 UnitLeftWater=6
       # UnitTaken=5 UnitLoaded=3 UnitLeftAir=2 UnitCloaked=1]", first line 'UnitEnteredWater 21355 308 1' -> 'UnitEnteredWater
       # 6800 52 0' (the spectator now sees team 0's view: its first event is team 0's own unit), and "c2: FAIL - block
       # 'chk_results_ui|#B EV 0' differs [675 differ, 0 missing, 0 extra of 1660; by stream: chk_results_ui=455
       # chk_results=220] kinds: chk_results[uhm=440] chk_results_ui[pc=55124 u=38706 cmd=7108 UnitEnteredLos=5841
       # UnitEnteredRadar=5823 ids=5604 UnitCmdDone=2703 UnitCreated=1723 UnitFinished=1723 UnitIdle=1644 UnitDestroyed=1613
       # UnitEnteredWater=1506 UnitLeftLos=800 UnitLeftRadar=679 UnitCommand/64=238 UnitDamaged/64=155 UnitSeismicPing=98
       # UnitEnteredAir=40 UnitStunned=26 UnitLeftAir=19 UnitLeftWater=9 UnitGiven=6 UnitTaken=5 UnitLoaded=4
       # StockpileChanged=2 UnitFromFactory=2 boxAunits=2 boxBunits=2 UnitCloaked=1]"; the synced records are untouched
       # (measure.py 'SYNCED-FILE: all blocks identical'; c1/hc=25, c2/hc=622, hc/h1=566 as on the control; the 'uhm'
       # lines are the unsynced heightmap projection, read through the spectator's now-limited view). 'OVERALL: FAIL
       # [138.7s wall]', exit 1.
       needsFullMatrix = $true   # detects on another leg than h1 or between legs; the sweep runs -Mode check for it
       # 30 Sep 2026 (operator, C1): 'uhm' leaves this list - it moved on c1 and c2 only (sweep 27 Sep 2026), which write no
       # unsynced heightmap read since C1 (a side effect, not this idea's own record); the build is re-proved.
       expectedKinds = @('UnitEnteredRadar', 'UnitEnteredLos', 'pc', 'u', 'cmd', 'UnitCreated', 'UnitFinished', 'UnitCmdDone', 'UnitEnteredWater', 'UnitIdle', 'UnitDestroyed', 'ids', 'UnitCommand/64', 'UnitLeftLos', 'UnitDamaged/64', 'UnitEnteredAir', 'UnitStunned', 'UnitLeftRadar', 'UnitSeismicPing', 'UnitGiven', 'UnitLeftWater', 'UnitTaken', 'UnitLoaded', 'UnitLeftAir', 'UnitCloaked')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'both spectator clients'' LuaUI records change from their first event block (team 0''s view instead of the map''s: ''UnitEnteredWater 21355 308 1'' -> ''6800 52 0'') and their unsynced heightmap lines move; every synced record and every other leg identical' },
