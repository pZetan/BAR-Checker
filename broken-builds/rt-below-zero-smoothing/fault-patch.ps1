# rt (25 Sep 2026), "new 66.txt" comment 6, item 1's variant (the operator, 25 Sep): at 1x the smoothing value can come
# out below zero, units drawn behind their last position. The base computes the interpolation coefficient from the time
# since the last sim frame (CGame::UpdateUnsynced, Game.cpp:1268: timeOffset = elapsed ms x weightedSpeedFactor, never
# negative) and the draw shows mix(previous, current, offset). THIS BUILD, past frame 600, takes 0.5 off the coefficient
# on every draw, so the drawn position lies behind the previous frame's position by up to half a frame of motion. The
# rt leg's 'rt behind' set (probes whose view x fell below the previous frame's sim x) carries it.
# 30 Sep 2026 (review row 76; the operator, question 11 of the same day: a gate that only fitted gui4's timeline moves):
# the gate is frame 60 now - the player leg gui3 draws live at speed 1 from 60 to its quit at 360 and the wrapper's
# 'rtbehind' rule reads every unpaused draw's offset of 61-360 (chk3-run.ps1 Write-DrawsStream; base: none below zero).
@{
name = 'rt-below-zero-smoothing'
file = 'rts\Game\Game.cpp'
target = 'spring'
expectedExit = 1
expectedKinds = @('rtbehind')   # MEASURED: to fill from the proof run (gui3 '#B DRAWSPERLEG rtbehind')
# MEASURED 25 Sep 2026 against the rt-b4 pin: rt FAIL from '#B EV 1200', kinds chk_results_ui[rt=8 floor=2] - 'rt behind' full at
# EV 1200 and EV 1440 against 'none'; OVERALL FAIL 190.5 s wall.
cluster = 'rt / comment 6 item 1 variant: the interpolation coefficient below zero, units drawn behind their last position'
collector = "the rt leg's 'rt behind' set at EV 1200 and EV 1440"
find = @('		globalRendering->timeOffset = (currentTime - lastFrameTime).toMilliSecsf() * globalRendering->weightedSpeedFactor;
')
repl = @('		globalRendering->timeOffset = (currentTime - lastFrameTime).toMilliSecsf() * globalRendering->weightedSpeedFactor;
		// ONE FAULT (rt, 25 Sep 2026; the gate 60 since 30 Sep 2026): past frame 60 the smoothing value comes out below zero
		if (gs->frameNum > 60)
			globalRendering->timeOffset -= 0.5f;
')
}
