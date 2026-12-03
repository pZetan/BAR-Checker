# rt (25 Sep 2026), "new 66.txt" comment 6, item 2: "Frame rate held near the simulation rate when the simulation is
# light - the draw waits once per simulation frame for the next frame's GameFrame call". In this engine the draw and
# the sim share the main loop: the base draws whenever the loop comes round (CGame::UpdateUnsynced, Game.cpp:1258, a
# draw needs no new sim frame). THIS BUILD, past frame 60 and while not paused, skips every draw that has no new sim
# frame behind it (DrawSkip, the path the minimised window takes), so the draw rate equals the sim rate however light
# the sim is. The rt leg's light-sim floor carries it: 'floor light-draws-per-frame <draws per sim frame over 60-240>
# >= 2.0' at EV 240 (four units on the map before the 6.1K spawn; the base draws several times per sim frame).
# 30 Sep 2026 (review row 80): the wrapper's 'lightdraws' rule on gui3's raw draws carries it - some sim frame at speed 1
# drawn twice or more between 61 and 360 on the base, none under this build (chk3-run.ps1 Write-DrawsStream).
@{
name = 'rt-draw-held-to-the-sim-rate'
file = 'rts\Game\Game.cpp'
target = 'spring'
expectedExit = 1
expectedKinds = @('lightdraws')   # MEASURED: to fill from the proof run (gui3 '#B DRAWSPERLEG lightdraws')
# MEASURED 25 Sep 2026 against the rt-b4 pin: rt FAIL from '#B EV 240', kinds chk_results_ui[floor=2] - 'floor light-draws-per-frame
# 1.0 >= 2.0' against the base's 3.9; OVERALL FAIL 187.3 s wall.
cluster = 'rt / comment 6 item 2: the frame rate held to the simulation rate with a light simulation'
collector = "the rt leg's light-sim floor at EV 240"
find = @('	const bool newSimFrame = (lastSimFrame != gs->frameNum);
	numDrawFrames++;
')
repl = @('	const bool newSimFrame = (lastSimFrame != gs->frameNum);
	// ONE FAULT (rt, 25 Sep 2026): past frame 60 a draw without a new sim frame behind it is skipped
	if (gs->frameNum > 60 && !newSimFrame && !gs->paused) {
		DrawSkip();
		return true;
	}
	numDrawFrames++;
')
}
