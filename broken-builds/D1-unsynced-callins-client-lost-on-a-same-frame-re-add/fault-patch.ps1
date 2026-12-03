# D1 (the reviewer table, reopened 25 Sep 2026): "/luarules reloadunsynced and /luagaia reloadunsynced mid-game ... runs
# on the sim thread (NetCommands.cpp:1469-1474). It rebuilds a Lua state and the event lists there while the main thread
# draws". Only the chat branch of the /luarules and /luagaia handler was moved back to the main thread in the port
# (LuaHandleSynced.cpp:2497); reloadunsynced, reload, enable, disable, ucallins and scallins still add and remove event
# clients on the sim thread with no lock while the main thread walks the lists to draw (EventHandler.cpp:65-72). The
# checker's trigger: 'luarules ucallins' sent TWICE in the same frame on every frame of 1801-1860 (cheats are on from
# f=730) - the handler toggles the unsynced LuaRules event client (SyncedGameCommands.cpp:365-380: HasClient ->
# RemoveClient, else AddClient), so a pair inside one frame is remove-then-add and the stock engine shows no change.
# THIS BUILD loses the add: an AddClient of a handle removed in the same sim frame is dropped, so the first pair of the
# window leaves the unsynced LuaRules handle without its event client for the rest of the game (every later pair is a
# lost add again). Its callins stop: the unsynced gadget's GameFrame, Update, GotChatMsg and the rest - the 8x chat is
# never sent, the 9q hold never runs on the normal legs, the lifecycle counters stop - while the synced half, LuaUI and
# LuaGaia are untouched, and a run without the repeated toggle behaves as before.
@{
name = 'D1-unsynced-callins-client-lost-on-a-same-frame-re-add'
file = 'rts\Game\SyncedGameCommands.cpp'
target = 'both'
expectedExit = 1
expectedKinds = @('chat', 'dg', 'lifecycle')
# MEASURED 25 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe against the d1 pin: h1 FAIL from '#B S 4620' - kinds
# chk_results[chat=2101 dg=16 lifecycle=2] net[id54=2]: the 8x chat deliveries (GotChatMsg) are gone, the 'dg' switches the unsynced
# GameFrame sends at 4501 never arrive, the lifecycle counters stop, the net record is short of the unsent messages.
# Re-measured 15:05 against pin rt-a4 (the pairs sent by the widget): the same shape, h1 FAIL from '#B S 4620', chk_results=10 net=1.
cluster = 'D1: the /luarules handler edits the event-client lists on the sim thread; a re-add in the frame of a remove is lost and the unsynced LuaRules callins stop'
collector = 'the unsynced gadget''s records that depend on its callins from f=1801 on (the 8x chat block, the 9q hold records of the normal legs, the lifecycle line) and the census of its per-checkpoint kinds'
find = @('		if (eventHandler.HasClient(lh)) {
			eventHandler.RemoveClient(lh);
		} else {
			eventHandler.AddClient(lh);
		}
')
repl = @('		// ONE FAULT (D1, 25 Sep 2026): an AddClient of a handle removed in the same sim frame is lost
		static int lastRemoveFrame = -1;
		static const CLuaHandle* lastRemoved = nullptr;
		if (eventHandler.HasClient(lh)) {
			eventHandler.RemoveClient(lh);
			lastRemoveFrame = gs->frameNum;
			lastRemoved = lh;
		} else {
			if (gs->frameNum == lastRemoveFrame && lh == lastRemoved)
				return;
			eventHandler.AddClient(lh);
		}
')
}
