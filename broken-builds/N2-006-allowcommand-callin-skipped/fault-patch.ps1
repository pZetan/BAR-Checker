    @{ name    = 'N2-006-allowcommand-callin-skipped'
       cluster = 'N2-006 Command acceptance - the permission call-in is skipped: CSyncedLuaHandle::AllowCommand returns true without consulting the gadgets, so orders stock gadgets veto are accepted'
       collector = 'the raw ''UnitCommand/64'', ''UnitCmdDone'' and ''UnitIdle'' delivery lines in the ''#B EV'' blocks (chk3_oracle_ui.lua) and the SD ''cmd'' queues, compared by the wrapper against the embedded baseline'
       file    = 'rts\Lua\LuaHandleSynced.cpp'
       # CSyncedLuaHandle::AllowCommand (LuaHandleSynced.cpp:622) is the call-in through which BAR's
       # gadgets veto orders (51 gadgets define gadget:AllowCommand; unit_death_animations.lua refuses
       # orders to dying units, chk3_oracle.lua's f=960 wave orders reach such units). Past f=600 the
       # call-in returns true without calling Lua. gs resolves in this TU (GlobalSynced.h:38).
       find    = 'bool CSyncedLuaHandle::AllowCommand(const CUnit* unit, const Command& cmd, int playerNum, bool fromSynced, bool fromLua)' + [char]10 + '{' + [char]10 + '	RECOIL_DETAILED_TRACY_ZONE;'
       repl    = 'bool CSyncedLuaHandle::AllowCommand(const CUnit* unit, const Command& cmd, int playerNum, bool fromSynced, bool fromLua)' + [char]10 + '{' + [char]10 + '	RECOIL_DETAILED_TRACY_ZONE; if (gs->frameNum > 600) return true;'
       # MEASURED 5 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260905-221248-quick
       # vs control runs-v3/20260905-104634-check: every synced block identical (843/843); the UI file
       # differs in 5 EV blocks from '#B EV 1020' (2468 -> 2476 lines: commands the gadgets used to
       # refuse are now delivered), kinds chk_results_ui[UnitCommand/64=48 UnitCmdDone=2 UnitIdle=2];
       # wrapper "QUICK (incomplete): FAIL - block 'chk_results_ui|#B EV 1020' differs [5 differ, 0
       # missing, 0 extra of 1654; by stream: chk_results_ui=5]", exit 1.
       expectedKinds = @('UnitCommand/64', 'UnitCmdDone', 'UnitIdle')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'the AllowCommand call-in is skipped past f=600: 48 extra UnitCommand deliveries appear from EV 1020 with every synced block identical' },
