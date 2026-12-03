    @{ name    = 'W6-reloaded-ui-deaf-to-every-event'
       cluster = 'FW-W6 / events-threading#1 / events-threading#2 / game-pipeline#9 / lua-journal#1 / lua-journal#7 / lua-journal#9 - a reloaded LuaUI is left subscribed to nothing'
       collector = 'L stream: the EV tallies that the cluster says SURVIVE the reload (197 blocks past f=1400 in the baseline)'
       file    = 'rts\Lua\LuaHandle.cpp'
       # FIRST ATTEMPT MISSED - 1655 blocks identical - and the reason is worth more
       # than the case. It patched CLuaUI's eventHandler.AddClient(this), which is
       # LuaUI's ONLY AddClient and reads like the registration. But AddClient runs
       # inside the constructor, immediately after LoadCode and BEFORE ANY WIDGET HAS
       # LOADED, so WantsEvent is false for GameFrame and it registers nothing for it.
       # Widgets register their own callins afterwards through Script.UpdateCallin ->
       # CLuaHandle::UpdateCallIn -> eventHandler.InsertEvent. THAT is the path that
       # carries the callins, and it is the one patched here.
       # Same species as the W7 quadfield-overload miss already recorded in this file:
       # patch the path the code TAKES. GATE 7 proves an anchor resolves, never that
       # it is reached.
       # WIDER SCOPE THAN THE FIRST ATTEMPT, said out loud: UpdateCallIn is shared by
       # LuaUI, LuaRules and LuaGaia, so this also suppresses any handle updating a
       # callin after f=1300, not only the reloaded LuaUI. Still deterministic, and
       # the signature reads the L stream specifically.
       find    = '		eventHandler.InsertEvent(this, name);'
       repl    = '		if (!(gs->frameNum > 1300)) eventHandler.InsertEvent(this, name);'
       sig     = { param($ctl, $run)
                   ((Count-EvBlocksAfter $ctl 1400) -gt 0) -and
                   ((Count-EvBlocksAfter $run 1400) -eq 0) }
       expectedKinds = @('pc', 'u', 'cmd', 'ids', 'PlayerChanged', 'TeamDied', 'UnitCmdDone', 'FeatureDestroyed', 'gs', 'sel', 'selcount', 'selsorted', 'FeatureCreated', 'UnitIdle', 'StockpileChanged', 'UnitDestroyed', 'UnitFinished', 'UnitFromFactory', 'WidgetInit')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'the L stream stops emitting EV blocks after the reload, which the collector claims it survives' },

