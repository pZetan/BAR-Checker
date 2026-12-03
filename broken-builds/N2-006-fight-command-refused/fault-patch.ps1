    @{ name    = 'N2-006-fight-command-refused'
       cluster = 'N2-006 Command acceptance - a valid command is refused by the engine (CommandAI::AllowedCommand rejects FIGHT); the skipped-callin manifestation is the sibling build N2-006-allowcommand-callin-skipped, the factory-birth report the retained C2B-unitfromfactory-suppressed'
       collector = 'the SD ''cmd'' lines (Spring.GetUnitCommands, the real queue: id, tag, option bits, params per unit) and the S/U ''u'' lines, compared by the wrapper against the embedded baseline'
       file    = 'rts\Sim\Units\CommandAI\CommandAI.cpp'
       # CCommandAI::AllowedCommand (CommandAI.cpp:635) is the engine-side acceptance check every
       # order passes. Past f=600 it refuses CMD_FIGHT, so the f=960 recycle wave's FIGHT orders
       # (chk3_oracle.lua:1084 orderRole) never enter a queue. gs resolves in this TU.
       find    = 'bool CCommandAI::AllowedCommand(const Command& c, bool fromSynced)' + [char]10 + '{' + [char]10 + '	RECOIL_DETAILED_TRACY_ZONE;' + [char]10 + '	const int cmdID = c.GetID();'
       repl    = 'bool CCommandAI::AllowedCommand(const Command& c, bool fromSynced)' + [char]10 + '{' + [char]10 + '	RECOIL_DETAILED_TRACY_ZONE;' + [char]10 + '	const int cmdID = c.GetID(); if (gs->frameNum > 600 && cmdID == CMD_FIGHT) return false;'
       # MEASURED 5 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260905-132516-quick
       # vs control runs-v3/20260905-104634-check: S 600..960 identical; first divergent '#B SD 960'
       # with 121 ctl-only / 7 run-only cmd lines - the wave's FIGHT commands (id 16, e.g. 'cmd 17 1 16
       # 1 0 7700,0,3400') are absent from the run; '#B S 1020' then differs as the un-ordered wave
       # stands still; 807 of 1654 blocks differ, 0 missing; kinds cmd=1362 u=69900 pc=121720. Wrapper
       # "QUICK (incomplete): FAIL - block 'chk_results_ui|#B L 960' differs", exit 1.
       expectedKinds = @('cmd', 'u', 'pc')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'FIGHT refused past f=600: the wave''s cmd lines vanish at SD 960 and the units never move' },
