    @{ name    = 'R1-042-playback-system-message-prefixed'
       cluster = 'R1-042 Console text shown during replay playback - the system-message half: during demo playback every server system message is printed with a spurious ''[local] '' prefix'
       collector = 'the wrapper''s replay projection (Get-ReplayProjection: the h1 demo is played back by the same binary and the replay-only system messages are recorded verbatim into ''#B RPLPERLEG 0''), compared per-leg against the embedded baseline'
       file    = 'rts\Net\NetCommands.cpp'
       # CGame::ClientReadNet's NETMSG_SYSTEMMSG branch (NetCommands.cpp) prints the server's system
       # message with LOG("%s", sysMsg). When the client hosts a demo (gameSetup->hostDemo, true only during
       # playback) the build prefixes '[local] '. gameSetup resolves in this TU. No frame guard: the replay
       # leg has no live game of its own and the live legs never take the hostDemo branch (measured: every
       # live block identical).
       find    = '					LOG("%s", sysMsg.c_str());'
       repl    = '					LOG("%s%s", (gameSetup->hostDemo ? "[local] " : ""), sysMsg.c_str());'
       # MEASURED 6 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260906-004704-quick
       # vs control runs-v3/20260906-004424-check (the restored a437ae7b content, before the f=12960 R1-012 phases were added; the build was re-judged as declared in the 6 Sep 2026 01:44 sweep on the final content): live h1 identical (843 synced and 779 UI blocks);
       # h1-replay.txt control 'Connection attempt from UnnamedPlayer (spec)' / ' -> Connection established
       # (given id 1)' / 'Spectator UnnamedPlayer (spec) finished loading and is now ingame' -> run
       # '[local] Spectator UnnamedPlayer (spec) finished loading and is now ingame' (the prefixed
       # connection lines no longer match the projection's anchored patterns and drop out; the prefixed
       # spectator line is kept). Wrapper "QUICK (incomplete): FAIL - block 'replay|#B RPLPERLEG 0' differs
       # [1 differ, 0 missing, 0 extra of 1654; by stream: replay=1] kinds: replay[->=1 Connection=1
       # Spectator=1 [local]=1]", exit 1. (First measured 5 Sep 2026, runs-v3/20260905-232901-quick,
       # with the same outcome.)
       expectedKinds = @('Connection', 'Spectator')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'replay playback prints every system message with a ''[local] '' prefix: the RPLPERLEG block changes while every live block stays identical' },
