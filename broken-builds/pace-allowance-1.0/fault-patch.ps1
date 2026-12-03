# The 60% check (30 Sep 2026; review row 86, untrusted_old_notes\60-percent-idea.txt): the pacing rule aims the average sim
# share at wantedCpuUsage 0.60 (GameServer.cpp:934-961, SpeedControl 1), leaving room for frames longer than the mean. THIS
# BUILD aims it at 1.0 (Unit 9's change; the frames themselves unchanged): the server sets a speed at which the mean frame
# fills its period, so nearly every above-mean frame runs past the limit - units drawn ahead of their sim position with a
# visible correction. The checker's 60% leg h8 (the 6.1K-unit bench; since 3 Oct 2026 released alongside the other legs,
# -PaceAfterAll for the old order) writes every sim frame's times and the game speed the engine set raw; the wrapper's rule
# (Write-PaceStream since 3 Oct 2026, ruling 69: a frame over the time it had, 1000 / (30 x that game speed)) carries it.
@{
name = 'pace-allowance-1.0'
file = 'rts\Net\GameServer.cpp'
target = 'headless'
expectedExit = 1
expectedKinds = @('pace')   # MEASURED 30 Sep 2026, runs-v3/20260930-205720-check: h8 'pace window 1800-2789 frames 990 speed below-ceiling over-limit FAIL 24' (tolerance 5; period 14.73 ms, share 0.779); the control build read 0 over-limit frames the same day (runs-v3/20260930-210126-check)
cluster = 'The 60% reason: the pacing allowance raised to 1.0, frames unchanged'
collector = "h8's 'pace window <a>-<b> frames <n> speed below-ceiling over-limit <ok|FAIL n>' line"
find = @('		float wantedCpuUsage = (curSpeedCtrl == 1) ?  0.60f : 0.75f;
')
repl = @('		// ONE FAULT (the 60% check, 30 Sep 2026): the allowance 1.0 - the mean frame fills its period
		float wantedCpuUsage = (curSpeedCtrl == 1) ?  1.0f : 1.0f;
')
}
