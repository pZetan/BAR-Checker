# Review row 89 (1 Oct 2026; the operator's ruling 27 of the same day): a LuaGaia unsynced reload mid-game ('luagaia
# reloadunsynced', sent by the checker at 1901 on every host leg; B25 'also luagaia'). The engine's handler
# (SyncedGameCommands.cpp:383-390) frees and reloads the unsynced LuaGaia handle and reports it on the console: 'unsynced
# LuaGaia loaded' on success, 'loading unsynced LuaGaia failed' otherwise. The checker's record is that report: the UI
# oracle records the success line per leg (chk3_oracle_ui.lua AddConsoleLine, the '#B EVPERLEG all' block). THIS BUILD,
# past frame 1000 and for LuaGaia only, makes the reload's load half (CSplitLuaHandle::LoadUnsynced) return false after
# ReloadUnsynced has freed the handle, by the engine's own load-failure path (the fresh handle killed, false returned):
# the unsynced LuaGaia is gone for the rest of the game and the engine reports the failure instead of the success - the
# line the record holds is missing on every leg that sent the command (h1, h4, h32, gui, hc) and on the client that
# received it (c2). LuaRules' own reloadunsynced path is untouched.
@{
name = 'B25-luagaia-unsynced-reload-dropped'
file = 'rts\Lua\LuaHandleSynced.cpp'
target = 'headless'
expectedExit = 1
expectedKinds = @('Console')   # MEASURED 1 Oct 2026 (the third form), -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20261001-150223-quick: "h1: FAIL - block 'chk_results_ui|#B EVPERLEG all ##2' differs [2 differ, 0 missing, 0 extra of 819; by stream: diagerr=1 chk_results_ui=1] kinds: chk_results_ui[Console=1] diagerr[err=1]" - the 'Console unsynced LuaGaia loaded' line gone and the engine's 'Error: loading unsynced LuaGaia failed' in the diagnostics stream (err); the leg exits normally at 4829, exit 1
cluster = 'A LuaGaia unsynced reload mid-game drops the handle instead of reloading it'
collector = "the per-leg 'Console unsynced LuaGaia loaded' line of every leg that reloads"
find = @('	::new (&unsyncedLuaHandle) CUnsyncedLuaHandle(this, syncedLuaHandle.GetName(), syncedLuaHandle.GetOrder() + 1);

	if (!unsyncedLuaHandle.IsValid()) {
		unsyncedLuaHandle.KillLua();
		return false;
	}
')
repl = @('	::new (&unsyncedLuaHandle) CUnsyncedLuaHandle(this, syncedLuaHandle.GetName(), syncedLuaHandle.GetOrder() + 1);

	// ONE FAULT (review row 89, 1 Oct 2026): past frame 1000 the unsynced LuaGaia''s reload fails the way the engine''s own
	// load failure does - the fresh handle is killed and the load reports false, so the engine prints ''loading unsynced
	// LuaGaia failed'' and the handle stays dead but destructible at exit; the initial load (frame -1), the second game''s
	// load (frame 0) and LuaRules are untouched. (The form that returned before the placement new left a destroyed handle
	// for the destructor: an access violation at f=4829, runs-v3/20261001-141430-quick.)
	if (!unsyncedLuaHandle.IsValid() || (gs->frameNum > 1000 && syncedLuaHandle.GetName() == "LuaGaia")) {
		unsyncedLuaHandle.KillLua();
		return false;
	}
')
}
