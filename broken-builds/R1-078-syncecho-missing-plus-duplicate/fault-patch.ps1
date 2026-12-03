    @{ name    = 'R1-078-syncecho-missing-plus-duplicate'
       cluster = 'R1-078 Sync-response stream - the count-preserving half: the server never rebroadcasts the frame-660 sync response and rebroadcasts the frame-720 one twice, so the recorded stream keeps its 219 packets but not its content'
       collector = 'the ''#B NETSEQ 33'' block: one ''syncecho <index> <playerNum> <frameNum>'' line per SYNCRESPONSE packet the h1 demo holds, in demo order (chk3-run.ps1 NetProjection), compared per-leg against the embedded baseline and across legs; the per-leg ''#B NETPERLEG 33'' checksum line moves with it'
       file    = 'rts\Net\GameServer.cpp'
       # CGameServer::ProcessPacket rebroadcasts every client sync response whose frame is a multiple of
       # syncResponseEchoInterval = 60 (GameServer.cpp:1375-1376), and the client's demo records what its
       # link delivers in delivery order (NetProtocol.cpp:140). The build skips the echo for frame 660 and
       # sends the frame-720 echo twice: the packet count stays 219, so a count-only record could not see
       # it - the reason this build exists. Frame-specific, no guard needed (the packet's own frameNum).
       # Checker addition (chk3-run.ps1): the NETSEQ record, always emitted, never sorted; the ordering
       # rule (client sends per frame in frame order, every hop a FIFO, server echo every 60th frame) is
       # written at the emission site with its source lines.
       find    = '			if ((frameNum % syncResponseEchoInterval) == 0) {' + [char]10 + '				Broadcast((CBaseNetProtocol::Get()).SendSyncResponse(playerNum, frameNum, checkSum));'
       repl    = '			if ((frameNum % syncResponseEchoInterval) == 0 && frameNum != 660) {' + [char]10 + '				Broadcast((CBaseNetProtocol::Get()).SendSyncResponse(playerNum, frameNum, checkSum)); if (frameNum == 720) Broadcast((CBaseNetProtocol::Get()).SendSyncResponse(playerNum, frameNum, checkSum));'
       # MEASURED 6 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260906-165641-quick
       # vs control runs-v3/20260906-165244-check: every synced and UI block identical (measure.py: SYNCED-FILE
       # all blocks identical, UI-FILE all blocks identical); h1-net.txt holds 219 'syncecho' lines on both
       # sides and differs in exactly one, 'syncecho 11 0 660' -> 'syncecho 11 0 720' (the next lines
       # 'syncecho 12 0 720', 'syncecho 13 0 780' are unchanged), and the checksum line goes 'SYNCRESPONSE
       # n=219 41a0b6415724288c3c3edf29' -> 'SYNCRESPONSE n=219 9be69a05f91709b3daecad03' (count unchanged);
       # wrapper "QUICK (incomplete): FAIL - block 'net|#B NETPERLEG 33' differs [2 differ, 0 missing, 0
       # extra of 1660; by stream: net=2] kinds: net[SYNCRESPONSE=4 syncecho=2]", exit 1.
       expectedKinds = @('SYNCRESPONSE', 'syncecho')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'one echo dropped and one doubled with the count unchanged: ''syncecho 11 0 660'' becomes ''syncecho 11 0 720'', every other record identical' },
