# The 60% check's CONTROL (30 Sep 2026; untrusted_old_notes\60-percent-idea.txt: 'a build that slows every sim frame by the
# same factor: the check must pass it'). THIS BUILD busy-waits, inside the Sim timer before GameFramePost, for half of the
# time the frame has taken so far: every frame 1.5 x slower, the same factor for all, so the pacing rule sets a lower speed
# and the share of frames over the time they had (since 3 Oct 2026, ruling 69: 1000 / (30 x the game speed the engine set);
# the window's mean period before) stays where the base has it. Declared as the PASS it must produce.
@{
name = 'pace-control-uniform-slowdown'
file = 'rts\Game\Game.cpp'
target = 'headless'
expectedExit = 0
expectedKinds = @()   # MEASURED 30 Sep 2026, runs-v3/20260930-210126-check: h8 PASS, 'over-limit 0' under the uniform slowdown (period 38.87 ms, share 0.551); the allowance build read 24 the same day
cluster = 'The 60% reason, control: every sim frame slowed by the same factor'
collector = "h8's 'pace ...' line must read ok"
find = @('		playerHandler.GameFrame(gs->frameNum);
		eventHandler.GameFramePost(gs->frameNum);
')
repl = @('		playerHandler.GameFrame(gs->frameNum);
		// CONTROL (the 60% check, 30 Sep 2026): the frame slowed by half of its own time so far - the same factor for every frame
		{
			const spring_time chkT0 = spring_gettime();
			const spring_time chkSpan = spring_time::fromNanoSecs((chkT0 - lastFrameTime).toNanoSecsi() / 2);
			while ((spring_gettime() - chkT0) < chkSpan) { }
		}
		eventHandler.GameFramePost(gs->frameNum);
')
}
