    @{ name    = 'R1-078-demo-recorder-stops-early'
       cluster = 'R1-078 Sync-response stream - the truncated-recorder half: the demo recorder writes nothing after the 35th sync-response packet, so the recorded stream ends at frame 2040'
       collector = 'the ''#B NETSEQ 33'' block (chk3-run.ps1 NetProjection): the ''syncecho'' lines 35..75 are absent; the other NET blocks and the replay projection of the truncated demo move with it'
       file    = 'rts\System\LoadSave\DemoRecorder.cpp'
       # CDemoRecorder::SaveToDemo (DemoRecorder.cpp:127) appends every packet to the in-memory demo
       # stream. The build counts id-33 packets and, from the 36th on, returns before appending anything
       # - the recorder stops at frame 2040 and the demo the h1 leg writes ends there. (7 Sep 2026: the
       # threshold was 100 = frame 5940 on the 13200-frame run; with END at 4800 the run holds only 80
       # echoes, so the fault never fired - the threshold follows the run (35th echo = frame 2040, 42.5 %
       # in). Same fault, same guard (the packet count), one rebuilt exe.) Guard-free (no
       # frame counter in this TU; the packet count is the guard). The replay projection then plays a
       # demo that ends early.
       find    = '	chunkHeader.modGameTime = modGameTime;'
       repl    = '	static int chkSeen = 0; static bool chkStopped = false; if (length > 0 && buf[0] == 33 && ++chkSeen > 35) chkStopped = true; if (chkStopped) return; chunkHeader.modGameTime = modGameTime;'
       # MEASURED 6 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260906-165931-quick
       # vs control runs-v3/20260906-165244-check: every synced and UI block identical; the h1 demo shrinks
       # from 45,226 to 24,099 bytes (13,895 -> 6,454 chunks, last chunk KEYFRAME 6032); h1-net.txt
       # 'KEYFRAME n=819' -> 'n=378', 'SYNCRESPONSE n=219 41a0b641...' -> 'SYNCRESPONSE n=100
       # 3e70609b57ec68f7dc3b9c7d', 'GAME_FRAME_PROGRESS n=88' -> 'n=41', and the NETSEQ block holds 100
       # 'syncecho' lines ending 'syncecho 99 0 5940' where the control holds 219 (lines 100..218 absent).
       # PLAYERSTAT and GAMEOVER stay n=1 because BAR's game_end gadget declares the game over early
       # (chunks 1385-1421 of 13,895, before the cut) while the sim runs on to 13200; the replay projection
       # (connection lines only) is unchanged. Wrapper "QUICK (incomplete): FAIL - block 'net|#B NETPERLEG
       # 1' differs [4 differ, 0 missing, 0 extra of 1660; by stream: net=4] kinds: net[syncecho=119
       # SYNCRESPONSE=4 GAME_FRAME_PROGRESS=2 KEYFRAME=2]", exit 1.
       # RE-MEASURED 7 Sep 2026, threshold 35 on the 4800-frame timeline, -Mode quick -HeadlessExe
       # spring-broken-headless.exe, runs-v3/20260907-190930-quick vs control runs-v3/20260907-185930-check:
       # "QUICK (incomplete): FAIL - MISSING block 'net|#B NETPERLEG 1 ##2' (short output = FAIL) [5 differ,
       # 16 missing, 0 extra of 766; by stream: net=21] kinds: net[syncecho=55 SYNCRESPONSE=6
       # GAME_FRAME_PROGRESS=3 KEYFRAME=3 AI_STATE_CHANGED=1 CHAT=1 PATH_CHECKSUM=1 PAUSE=1 PLAYERNAME=1
       # RANDSEED=1 SETPLAYERNUM=1 STARTPLAYING=1 STARTPOS=1 SYSTEMMSG=1 TEAM=1 USER_SPEED=1 id53=1]", exit 1:
       # the stream ends after the 35th echo, the second game's NET blocks are missing (the static counter
       # keeps the recorder stopped across the reload), every declared kind moved; wall 76.2 s.
       expectedKinds = @('syncecho', 'SYNCRESPONSE', 'GAME_FRAME_PROGRESS', 'KEYFRAME')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'the recorder stops after the 35th sync response: ''syncecho'' lines 35..75 are missing, the frame-paced NET counts shrink, the replay ends early' },
