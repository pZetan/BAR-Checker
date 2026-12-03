# rt (25 Sep 2026), "new 66.txt" comment 6, item 3: "Frame-time spikes whenever something is selected - the draw waits
# for the simulation to finish its frame several times per draw frame" (placing a building too: the build preview reads
# the sim directly). In this engine the draw and the sim share the main loop, so a draw that waits on the sim shows as
# draws that do not happen while sim frames pass. THIS BUILD, past frame 900 and while units are selected, skips every
# draw until twelve sim frames have passed since the last drawn one (DrawSkip). The rt leg selects 500 team-0 units
# with a build placement active from 900 to 1440; its heavy-sim floor 'floor heavy-max-frames-per-draw <largest number
# of sim frames between two draws over 900-1440> <= 10' at EV 1440 carries it.
# 30 Sep 2026 (review row 81; the operator, question 11 of the same day): the gate is frame 30 now - gui2 selects every
# unit for 56-93 and the wrapper's 'heavymax' rule compares the frame gaps between the draws of 57-92 (selected) with
# 20-55 (no selection) (chk3-run.ps1 Write-DrawsStream; base: no draw waits).
@{
name = 'rt-draw-waits-on-the-selection'
file = 'rts\Game\Game.cpp'
target = 'spring'
expectedExit = 1
expectedKinds = @('heavymax')   # MEASURED 30 Sep 2026 (runs-v3/20260930-163351-check) and 1 Oct 2026 (runs-v3/20261001-132035-check): gui2 FAIL on 'B-cadence FAIL' alone - B 3 draws, every gap 12 frames at the sim rate (~400 ms), A's median 1; the record's rule since 1 Oct evening: the median of the gaps that run at the sim rate (chk3-run.ps1 Write-DrawsStream), the same two runs re-read under it; the re-proof run of the rule runs-v3/20261001-201435-check: gui2 FAIL - heavymax 'B-cadence FAIL' (A draws 94, median gap 1; B draws 3, median gap 12) and, beside it, the cap stream's k18 line (the draw-order record: 111 backward samples under a draw held to every twelfth frame); the variance of the same evening (tools/wall-time-variance/logs/20261001-201930, baseline + 10 checks) read 'ok' in every run
# MEASURED 25 Sep 2026 against the rt-b4 pin: rt FAIL from '#B EV 1440', kinds chk_results_ui[floor=2] - 'floor heavy-max-frames-per-draw
# 14 <= 10' against the base's 2; OVERALL FAIL 185.3 s wall.
cluster = 'rt / comment 6 item 3: the draw waits for the simulation several times per draw frame while something is selected'
collector = "the rt leg's heavy-sim floor at EV 1440 (500 units selected, a solar placement active)"
find = @('	const bool newSimFrame = (lastSimFrame != gs->frameNum);
	numDrawFrames++;
')
repl = @('	const bool newSimFrame = (lastSimFrame != gs->frameNum);
	// ONE FAULT (rt, 25 Sep 2026; the gate 30 since 30 Sep 2026): past frame 30, with units selected, no draw until twelve sim frames have passed
	{
		static int chkLastDrawnSimFrame = -1;
		if (gs->frameNum > 30 && !gs->paused && !selectedUnitsHandler.selectedUnits.empty() && (gs->frameNum - chkLastDrawnSimFrame) < 12) {
			DrawSkip();
			return true;
		}
		chkLastDrawnSimFrame = gs->frameNum;
	}
	numDrawFrames++;
')
}
