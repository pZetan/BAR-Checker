    @{ name    = 'xp4-ui-vfs-loadfile-refuses-files-over-512k'
       cluster = 'Stock widget set under the engine (operator, 17 Sep 2026: the gui2 leg runs BAR''s default widgets; a tuned engine that breaks one of them must show).'
       collector = 'the gui2 leg''s per-leg L stream: the widget handler''s own console lines ''Failed to load: ...'' and ''Removed widget: ...'' (barwidgets.lua:522-604, :845) verbatim, chk3_oracle_ui.lua AddConsoleLine (gui2 only, per leg). A roster of loaded widgets at each hold was tried the same day and withdrawn: self-removals in widget:PlayerChanged key on a net message''s arrival and moved under sweep load in 18 unrelated cases. Stock engine, measured 17 Sep 2026: ten ''Failed to load'' lines (nine files without GetInfo, widget_selector.lua''s fonts include), identical over ten checks and the sweep.'
       file    = 'rts\Lua\LuaVFS.cpp'
       target  = 'spring'
       # VFS.LoadFile from an unsynced Lua state returns nil for any file above 512 KiB. BAR's gui_pip.lua (863 KiB) is the one
       # widget file above it, so the handler prints 'Failed to load: gui_pip.lua  (missing file: ...)' and the Notifications widget
       # removes itself. Nothing keyed to the scenario; synced loads untouched (the sim is identical).
       # Run: -Mode check -GuiExe spring-broken.exe (the gui2 leg is part of every check).
       find    = @('	string data;
	if (LoadFileWithModes(filename, data, GetModes(L, 2, synced)) == 1) {
		LuaUtils::TracyRemoveAlsoExtras(data.data());
		lua_pushsstring(L, data);
		return 1;
	}
	return 0;
')
       repl    = @('	string data;
	if (LoadFileWithModes(filename, data, GetModes(L, 2, synced)) == 1) {
		// chk broken build (17 Sep 2026): the UNSYNCED loader answers nothing for a file above 512 KiB (BAR''s
		// gui_pip.lua is 863 KiB; the widget handler reports it as a missing file, barwidgets.lua:522)
		if (!synced && data.size() > (512u * 1024u))
			return 0;
		LuaUtils::TracyRemoveAlsoExtras(data.data());
		lua_pushsstring(L, data);
		return 1;
	}
	return 0;
')
       expectedKinds = @('Console')   # record kinds this build must move
       sigName = 'EVPERLEG all of gui2: ''Console Failed to load: gui_pip.lua  (missing file: ...)'' and ''Console Removed widget: Notifications'' present' },
