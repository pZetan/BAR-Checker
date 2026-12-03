    @{ name    = 'pl4-text-render-clipped-at-eight-glyphs'
       cluster = 'Player list - the bottom-right player list incorrect, such as not displaying all the players (operator, 16 Sep 2026, idea 4 of 5). The list is drawn by the game''s widget through gl.Text -> CglFont::glPrint -> CglFont::RenderStringImpl (glFont.cpp:723); a string the renderer cuts short or drops leaves a player without a readable name.'
       collector = 'the ''name <roster name> found|missing'' lines of ''#B CAPPERLEG spawned'' and ''#B CAPPERLEG 9q'' (chk3-run.ps1 Measure-Capture: Windows OCR over the player-list rectangle named by the widget marker, each roster name from the marker looked up in the folded OCR text; gui2 leg); per-leg digest comparison against the embedded baseline.'
       file    = 'rts\Rendering\Fonts\glFont.cpp'
       target  = 'spring'    # gui binary only: text is rendered on the draw path
       # RenderStringImpl stops after the eighth glyph of every string (a glyph budget one order too
       # small): the nine-letter AI name is drawn without its last letter, the seven-letter one whole.
       find    = '	// check for end-of-string
	while (!SkipColorCodesAndNewLines(ustr, currentPos, skippedLines)) {
		curGlyphIdx = utf8::GetNextChar(ustr, currentPos);
'
       repl    = '	int chkGlyphs = 0;
	// check for end-of-string
	while (!SkipColorCodesAndNewLines(ustr, currentPos, skippedLines)) {
		if (++chkGlyphs > 8) break;
		curGlyphIdx = utf8::GetNextChar(ustr, currentPos);
'
       # Run: -Mode check -Gui2 -GuiExe spring-broken.exe (stock headless legs).
       expectedKinds = @('name')   # record kinds this build must move
       sigName = 'CAPPERLEG spawned/9q: ''name BamBamRVW found'' becomes ''missing''; ''name Xehrath found'' stays' },
