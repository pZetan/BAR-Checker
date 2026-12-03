    @{ name    = 'N3-002-stray-dir-in-writedir'
       cluster = 'N3-002 On-disk footprint - the write-directory half: at f=700 the engine creates a directory of its own (chkprobe) inside its write directory'
       collector = 'the ''entry <path>'' lines of the ''#B FOOTPRINTPERLEG 0'' block (every file and directory under the leg''s write directory, sorted, digits normalised, demo files collapsed), compared per-leg against the embedded baseline'
       file    = 'rts\System\SpringApp.cpp'
       # SpringApp::Update runs once per main-loop pass on the main thread. At the first pass from f=700 on the
       # build creates <writedir>/chkprobe through FileSystem::MkDir and dataDirLocater.GetWriteDirPath(), once
       # (a function-local flag); gs, FileSystem and dataDirLocater resolve in this TU (SpringApp.cpp includes
       # GlobalSynced.h, FileSystem.h and DataDirLocater.h).
       # 4 Oct 2026 (the operator's decision): the first form made the directory only when a pass landed exactly
       # on f=700 ('if (gs->frameNum == 700)'); a fast leg runs several sim frames per pass and can skip it, so the
       # build then had no fault at all - the 4 Oct full sweep: h1 caught it, h4 and h32 PASSed (the sweep before:
       # all three caught it). The first form's patch and exe are kept in superseded-4oct-exact-frame-700\.
       find    = '	configHandler->Update();' + [char]10 + '	globalRendering->UpdateWindow();'
       repl    = '	configHandler->Update();' + [char]10 + '	globalRendering->UpdateWindow(); { static bool chkProbeMade = false; if (!chkProbeMade && gs->frameNum >= 700) { chkProbeMade = true; FileSystem::MkDir(dataDirLocater.GetWriteDirPath() + "/chkprobe"); } }'
       # MEASURED 5 Oct 2026 (this form), -Mode check -LegList h1,h4,h32 -HeadlessExe spring-broken-headless.exe against
       # baseline 5dbb4b56, twice: runs-v3/20261005-014611-check and 20261005-015028-check - h1, h4 and h32 each FAIL on
       # 'footprint|#B FOOTPRINTPERLEG 0' [1 differ of 821 / 819] kinds: footprint[entry=1] ('entry chkprobe/'), every
       # other block identical, exit 1.
       # (the first form) MEASURED 6 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260906-060112-quick
       # vs control runs-v3/20260906-055535-check: h1-footprint.txt gains one line, 'entry chkprobe/' (the
       # directory the engine created in its write directory at f=700); every other block identical (1657 of
       # 1658); wrapper "QUICK (incomplete): FAIL - block 'footprint|#B FOOTPRINTPERLEG 0' differs [1 differ, 0
       # missing, 0 extra of 1658; by stream: footprint=1] kinds: footprint[entry=1]", exit 1. (Identical
       # outcome in the first measurement, runs-v3/20260906-043701-quick vs control 042117-check.)
       expectedKinds = @('entry')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'a stray directory in the write directory: ''entry chkprobe/'' appears in FOOTPRINTPERLEG' },
