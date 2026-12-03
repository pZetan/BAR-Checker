    @{ name    = 'N2-003-demo-drops-syncresponse'
       cluster = 'N2-003 Demo recording - the recorder writes a different packet stream (one message type never reaches the demo)'
       collector = 'the NET view: the demo the h1 leg wrote, digested per message id (chk3-run.ps1 NET view, ''SYNCRESPONSE n=<count> <digest>'' in ''#B NETPERLEG 33''), compared by the wrapper against this leg''s baseline'
       file    = 'rts\System\LoadSave\DemoRecorder.cpp'
       # CDemoRecorder::SaveToDemo (DemoRecorder.cpp:127) appends every packet to the demo stream.
       # The fault drops every packet whose id is NETMSG_SYNCRESPONSE (33), so the recorded demo lacks
       # the engine's own sync-response echoes. Guard-free (no frame counter in this TU).
       find    = '	chunkHeader.modGameTime = modGameTime;'
       repl    = '	if (length > 0 && buf[0] == 33) return; chunkHeader.modGameTime = modGameTime;'
       # MEASURED 5 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260905-131748-quick
       # vs control runs-v3/20260905-104634-check: every synced and UI block identical (843/779);
       # h1-net.txt lacks the line 'SYNCRESPONSE n=219 e8cf55d4a3882a328e8b2df2' and its block; wrapper
       # "QUICK (incomplete): FAIL - MISSING block 'net|#B NETPERLEG 33' (short output = FAIL)",
       # kinds net[SYNCRESPONSE=1], exit 1.
       expectedKinds = @('SYNCRESPONSE')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'sync-response packets never reach the demo: the NET view block for id 33 goes missing, everything else identical' },
