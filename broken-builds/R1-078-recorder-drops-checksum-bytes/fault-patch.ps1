    @{ name    = 'R1-078-recorder-drops-checksum-bytes'
       cluster = 'R1-078 Sync-response stream structure (Main 1b): the demo recorder writes every SYNCRESPONSE chunk as six bytes, player and frame without the checksum, identically on every run'
       collector = 'the ''#B NETSEQ 33'' block (chk3-run.ps1 NetProjection): an id-33 chunk of any length but ten writes a ''syncmalformed <index> len <n>'' line instead of a ''syncecho'' line, compared per-leg against the embedded baseline and across legs; the truncated packets also hash differently in the per-leg ''#B NETPERLEG 33'' block (the engine''s running checksum of every instrumented synced write, echoed every 60 frames, chk3-run.ps1 NetProjection), compared against the embedded baseline'
       file    = 'rts\System\LoadSave\DemoRecorder.cpp'
       # CDemoRecorder::SaveToDemo (DemoRecorder.cpp:127) appends each packet with its length. The build
       # appends only the first six bytes of every ten-byte id-33 packet and shortens the chunk header
       # to match, so the recorded stream is structurally valid but every sync response lacks its
       # checksum. Guard-free (no frame counter in this TU). Before the fix the projection accepted any
       # id-33 chunk of six bytes or more and wrote the same 'syncecho' line - checked directly with a
       # crafted six-byte demo, which produced the 219 'syncecho' lines of the control - so this fault
       # was visible only through the checksum line's digest, and the between-runs bonus cannot see it
       # at all because every run records the same truncated stream.
       find    = '	chunkHeader.length = length;' + [char]10 + '	chunkHeader.swab();' + [char]10 + '	demoStreams[isServerDemo].append(reinterpret_cast<const char*>(&chunkHeader), sizeof(chunkHeader));' + [char]10 + '	demoStreams[isServerDemo].append(reinterpret_cast<const char*>(buf), length);' + [char]10 + '	fileHeader.demoStreamSize += (length + sizeof(chunkHeader));'
       repl    = '	const unsigned chkLen = (length == 10 && buf[0] == 33) ? 6u : length; chunkHeader.length = chkLen;' + [char]10 + '	chunkHeader.swab();' + [char]10 + '	demoStreams[isServerDemo].append(reinterpret_cast<const char*>(&chunkHeader), sizeof(chunkHeader));' + [char]10 + '	demoStreams[isServerDemo].append(reinterpret_cast<const char*>(buf), chkLen);' + [char]10 + '	fileHeader.demoStreamSize += (chkLen + sizeof(chunkHeader));'
       # MEASURED 7 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260907-003629-quick vs control runs-v3/20260907-003212-check
       # (hex-float baseline of 7 Sep 2026): the h1 demo holds 219 six-byte id-33 chunks; '#B NETSEQ 33' carries 219 'syncmalformed <i> len 6' lines where the control carries 219 'syncecho' lines (kinds syncecho=219 syncmalformed=219); the checksum line goes 'SYNCRESPONSE n=219 41a0b6415724288c3c3edf29' -> 'SYNCRESPONSE n=219 83a913b70e7289d4a018b450' because the truncated payloads hash differently; every synced and UI block identical. Before the fix the same six-byte demo produced the control's 219 'syncecho' lines (crafted-demo check, 6 Sep 2026)
       # SYNCED-FILE: all blocks identical; UI-FILE: all blocks identical
       # wrapper: QUICK (incomplete): FAIL - block 'net|#B NETPERLEG 33' differs  [2 differ, 0 missing, 0 extra of 1660; by stream: net=2]  kinds: net[syncecho=219 syncmalformed=219 SYNCRESPONSE=4]  [85.2s]
       # exit 1.
       expectedKinds = @('syncecho', 'syncmalformed', 'SYNCRESPONSE')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'every recorded sync response is six bytes: 219 ''syncmalformed'' lines replace the 219 ''syncecho'' lines, every other record identical' },
