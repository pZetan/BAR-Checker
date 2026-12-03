    @{ name    = '8x-unsynced-gotchatmsg-off-thread'
       cluster = '8x - luarules delivery into the unsynced handler: the unsynced GotChatMsg call of a ''luarules <msg>'' command runs on a second thread while the main thread keeps using the unsynced LuaRules state (the class of a candidate with a separate sim thread preparing the unsynced call while presentation uses that state; operator, 16 Sep 2026)'
       collector = 'the ''chat <player> <hex bytes>'' lines of ''#B CHATPERLEG all'' (chk3_oracle.lua unsynced half, gadget:GotChatMsg: every ''chkora:8x:'' delivery in arrival order, sender id and message bytes, the arrival frame not recorded), compared per-leg against the embedded baseline; plus the exit-code and stream-completeness arms for the crash outcome. Race detection is statistical, by repetition.'
       file    = 'rts\Game\SyncedGameCommands.cpp'
       # The forward site of ExecuteSyncedLuaAction (SyncedGameCommands.cpp:397): the base engine calls
       # handler->GotChatMsg, i.e. CSplitLuaHandle::GotChatMsg = synced || unsynced on the main thread
       # (LuaHandleSynced.h:185). The build keeps the synced call where it is and hands the UNSYNCED
       # call to a detached spring::thread (SpringThreading.h via GameServer.h), so it runs against the
       # unsynced LuaRules state while the main thread may be inside it (the oracle's gadget:Update busy
       # workload widens that window). Delivery on the right thread but delayed would be a different
       # fault and is not this build.
       find    = '		handler->GotChatMsg(arg, action.GetPlayerID());'
       repl    = '		{ const int chkPid = action.GetPlayerID(); const std::string chkArg = arg; if (!handler->syncedLuaHandle.GotChatMsg(chkArg, chkPid)) { spring::thread([handler, chkArg, chkPid]() { handler->unsyncedLuaHandle.GotChatMsg(chkArg, chkPid); }).detach(); } }'
       # Run: -Mode quick -HeadlessExe spring-broken-headless.exe, repeated (statistical).
       # MEASURED 16 Sep 2026 (build 67.1 s), five quick runs against control runs-v3/20260916-142940-check, every
       # one FAIL-EXIT on h1 (exit 1), the unsynced LuaRules state torn inside the message window (f=2400-4500):
       #   runs-v3/20260916-144516-quick  f=3337 'callin=GotChatMsg ... attempt to concatenate a function value',
       #                                  Fatal content_error -> exit -1003
       #   runs-v3/20260916-144608-quick  GotChatMsg callin failures f=3451/3575, GameFrame callin failures from
       #                                  f=3600, access violation at f=4383 -> exit -1073741819
       #   runs-v3/20260916-144659-quick  GameFrame + GotChatMsg failures f=2942, LUA_ERRRUN f=3456, died f=3746 -> -1003
       #   runs-v3/20260916-144753-quick  'Abort / abnormal termination' mainThread=0 at f=2609 -> exit -1073740791
       #   runs-v3/20260916-144833-quick  heap corruption, no error line (last logged frame 2186) -> exit -1073740940
       # No run reached Shutdown, so 'chat' lines were never written (0 in every partial stream): the proof is the
       # exit-code arm, and like every other crash case this declaration names no kinds. The base engine's
       # CHATPERLEG holds 36 lines on h1 in every control run.
       sigName = 'the leg dies with the unsynced LuaRules state torn inside the chkora:8x window (five of five quick runs)' },
