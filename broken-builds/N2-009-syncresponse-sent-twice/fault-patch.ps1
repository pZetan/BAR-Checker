    @{ name    = 'N2-009-syncresponse-sent-twice'
       cluster = 'N2-009 Network message stream - a message type is sent twice per frame, so its count per carried frame doubles'
       collector = 'the NET view (''SYNCRESPONSE n=<count> <digest>'' in ''#B NETPERLEG 33'', chk3-run.ps1 NET view) compared by the wrapper against this leg''s baseline'
       file    = 'rts\Net\NetCommands.cpp'
       # CGame::ClientReadNet sends one NETMSG_SYNCRESPONSE per sim frame (NetCommands.cpp:624). Past
       # f=600 it sends it twice, so the server echoes twice and the recorded stream carries two
       # responses per echoed frame. gs resolves in this TU.
       find    = '				clientNet->Send(CBaseNetProtocol::Get().SendSyncResponse(gu->myPlayerNum, gs->frameNum, CSyncChecker::GetChecksum()));'
       repl    = '				clientNet->Send(CBaseNetProtocol::Get().SendSyncResponse(gu->myPlayerNum, gs->frameNum, CSyncChecker::GetChecksum())); if (gs->frameNum > 600) clientNet->Send(CBaseNetProtocol::Get().SendSyncResponse(gu->myPlayerNum, gs->frameNum, CSyncChecker::GetChecksum()));'
       # MEASURED 5 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260905-132015-quick
       # vs control runs-v3/20260905-104634-check: every synced and UI block identical; h1-net.txt
       # 'SYNCRESPONSE n=219 e8cf55d4a3882a328e8b2df2' -> 'SYNCRESPONSE n=427 0834230fed4b8df658665645'
       # (count and digest); wrapper "QUICK (incomplete): FAIL - block 'net|#B NETPERLEG 33' differs",
       # kinds net[SYNCRESPONSE=2], exit 1.
       expectedKinds = @('SYNCRESPONSE')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'sync responses sent twice past f=600: the NET view count for id 33 goes 219 -> 427, everything else identical' },
