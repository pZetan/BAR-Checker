# B5 / K25 (24 Sep 2026): the base honours globalQuit / globalReload at the main loop's top (SpringApp.cpp:927-931)
# after the frames already buffered ran and after ONE CGame::Draw whose UpdateUnsynced ran the Lua Update
# (Game.cpp:1409). This build runs one more SimFrame inside that Draw, right after the Lua Update, once per process
# (past f=600, so the first game's request at 4800 gets it; the in-process second game's does not): a sim step past
# the request's effective boundary. The unsynced gadget counts it in 'lifecycle post=' (base 0).
@{
name = 'B5-sim-step-after-quit-or-reload-request'
file = 'rts\Game\Game.cpp'
target = 'headless'
expectedExit = 1
expectedKinds = @('lifecycle')   # record kinds this build must move, copied from the FAIL line's kinds: part
# MEASURED 24 Sep 2026: -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260924-225454-quick against the b7fix pin (baseline 20260924-224322): "QUICK (incomplete): FAIL - block 'chk_results|#B SHUTDOWN 0' differs [1 differ, 0 missing, 0 extra of 780] kinds: chk_results[lifecycle=2]", exit 1, 83.2 s: the lifecycle line counts the extra sim step (post=1)
cluster = 'B5 / K25: one sim step after the quit or reload request took effect (after the first Update that followed it)'
collector = 'the ''lifecycle upd=<0|1> post=<n>'' line of the ''#B SHUTDOWN 0'' block (base upd=1 post=0 on every leg; the pre-Update net tail is never counted)'
find = @('	if (UpdateUnsynced(currentTimePreUpdate))
		return false;

	RmlGui::Update();
')
repl = @('	if (UpdateUnsynced(currentTimePreUpdate))
		return false;

	// ONE FAULT (B5 / K25, 24 Sep 2026): one sim step after the quit/reload request took effect - after the Lua
	// Update that UpdateUnsynced just ran, before the loop''s top honours the request; once per process, past f=600.
	if ((gu->globalQuit || gu->globalReload) && gs->frameNum > 600) {
		static bool chkExtraStep = false;
		if (!chkExtraStep) { chkExtraStep = true; SimFrame(); }
	}

	RmlGui::Update();
')
}
