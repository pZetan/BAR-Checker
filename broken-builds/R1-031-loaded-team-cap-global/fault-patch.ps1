    @{ name    = 'R1-031-loaded-team-cap-global'
       cluster = 'R1-031 Savegame restore - the team-cap half: after a creg load every team''s unit cap is set to the global maximum instead of its own share, so the loaded game''s team lines differ from the baseline''s loaded game'
       collector = 'the ''t <team> ... <units> <maxUnits> <isDead>'' lines of the sv leg''s ''#B S'' and ''#B U'' blocks (Spring.GetTeamMaxUnits, chk3_oracle.lua projectSynced), compared per-leg against the sv leg''s own embedded baseline (the loaded game of the base engine)'
       file    = 'rts\System\LoadSave\CregLoadSaveHandler.cpp'
       # CCregLoadSaveHandler::LoadGame (CregLoadSaveHandler.cpp:375) restores the Lua state, then the creg game
       # state (teams included) and deletes the collector (:397). The build sets every team's cap to
       # unitHandler.MaxUnits() right after that, the idea's own example ('every team's unit cap silently switches
       # from its per-team share to the global maximum'). Checker additions (7 Sep 2026): the UI oracle issues
       # 'save chk' at f=4260 on every leg (creg save written after that frame, SpringApp.cpp:923); chk3-run.ps1
       # runs a fifth leg 'sv' that loads h1's save on h1's configuration when h1 exits, records f=4261-4800,
       # is compared against its own baseline files, and prints its agreement with h1 as information only
       # (measured: the base engine's creg load is not lossless - dead team 0 returns with isDead 0 and a
       # 2461-unit cap, one weapon flag resets, the late-corner features then differ).
       find    = '		spring::SafeDelete(gsc);' + [char]10 + ''
       repl    = '		spring::SafeDelete(gsc); for (int t = 0; t < teamHandler.ActiveTeams(); t++) teamHandler.Team(t)->SetMaxUnits(unitHandler.MaxUnits());' + [char]10 + ''
       # MEASURED 7 Sep 2026, -Mode check -HeadlessExe spring-broken-headless.exe (h1, h4, h32 and the sv leg on the
       # broken binary, stock gui), runs-v3/20260907-072320-check vs control runs-v3/20260907-071903-check: h1, h4,
       # h32 and gui PASS (the fault lives in the load path only); the sv leg differs in 16 of its 58 blocks -
       # every 't' line of every S and U block from 12960 on carries the cap 32000 (unitHandler.MaxUnits(), the
       # sum of the shares) where the control's loaded game carries each team's share (8000 for the live teams, 0
       # for the dead ones: 't 1 ... 148 0 1' -> 't 1 ... 148 32000 1', 24 't' lines per S block); from S 13200
       # the late-corner records move with it ('f' 44, 'fori' 44, 'w' 2, 'u' / 'ori' / 'act' / 'ulife' one each)
       # and the id 33 checksum (4 net lines). Wrapper "sv: FAIL - block 'chk_results_ui|#B EV 13080' differs
       # [16 differ, 0 missing, 0 extra of 58; by stream: chk_results=14 net=1 chk_results_ui=1] kinds:
       # chk_results[pc=496 f=264 t=240 fori=44 wpn=42 q=8 u=8 w=8 act=4 ori=4 ulife=2 mt=1] net[SYNCRESPONSE=4]",
       # 'OVERALL: FAIL [131.2s wall]', exit 1. The (info) sv/h1 line reads as on the control (first differing
       # block '#B EV 12960'); it is not a verdict.
       needsFullMatrix = $true   # detects on another leg than h1 or between legs; the sweep runs -Mode check for it
       # 7 Sep 2026 (after the draw-path redo of the camera records and the box Gaia group): re-measured in the
       # sweep against control runs-v3/20260907-120956-check - "sv: FAIL - block 'chk_results_ui|#B EV 13080'
       # differs [17 differ, 0 missing, 0 extra of 59; by stream: chk_results=14 chk_results_ui=2 net=1] kinds:
       # chk_results[pc=476 f=288 t=240 wpn=50 fori=48 q=8 u=8 w=8 act=4 ori=4 mt=1] net[SYNCRESPONSE=4]": the
       # late-corner 'ulife' line no longer differs, the cap lines and the rest do; 'ulife' dropped from the list.
       # RE-MEASURED 7 Sep 2026 on the 4800-frame timeline (END 13200 -> 4800, the late window moved to f=4560): runs-v3/20260907-191119-check vs control runs-v3/20260907-185930-check: the save now at f=4260 (BASE-300, see the WHY note in chk3_oracle_ui.lua), the sv leg runs f=4261-4800; 'sv: FAIL - block chk_results_ui|#B EV 4680 differs [26 differ, 0 missing, 0 extra of 88; by stream: chk_results=24 chk_results_ui=1 net=1] kinds: chk_results[pc=904 t=432 f=288 wpn=88 fori=48 u=48 ori=24 w=20 act=18 q=12 mt=10 ulife=2] chk_results_ui[FeatureCreated=2 FeatureDestroyed=2] net[SYNCRESPONSE=4]'; every declared kind moved. Two of them need the window placed with care: 'fori' is written only at f % 600 == 0 (so END is a multiple of 600 and the S 4800 checkpoint sits in the sv window - at END 4560 / save 4260 it did not move) and 'w' (wind) moves only if the engine's wind draw near f=4511 comes well after the save (at END 4800 / save 4500 it did not move); wall 97.7 s.
       expectedKinds = @('t', 'pc', 'f', 'fori', 'wpn', 'q', 'u', 'w', 'act', 'ori', 'mt', 'SYNCRESPONSE')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'every team''s cap reads 32000 in the loaded leg''s ''t'' lines from S 12960 on (control 8000 / 0); the late-corner records and id 33 move from S 13200' },
