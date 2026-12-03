# The 60% check's LEGIT side (3 Oct 2026; the operator's ruling 66, item 3: a legit stand-in that must pass beside
# the fault that must fail; untrusted_old_notes\60-percent-idea.txt: pass a legit build with flatter frames + cheaper
# draws so the share can rise above 0.60). A stand-in, not a real optimisation: THIS BUILD raises the
# pacing allowance to 0.70 (GameServer.cpp:942, the line an earlier build raised to 1.0) AND flattens the frames - every sim frame
# busy-waits the same 20 ms at the control's spot (inside the Sim timer, before GameFramePost; the control build
# pace-control-uniform-slowdown waits half of each frame's own time instead). A constant added to every frame shrinks the
# frames' spread against their mean - no frame is added work above the others, so it adds no spike - and h8's measured
# whole frames (mean 15.6-16.1 ms, max 26.2-27.6 ms over 1800-2789, tools\sim-phases runs 20261003-024632 / 024749) become
# ~36 ms with a max ~1.3x the mean, inside the 1 / 0.70 = 1.43x a 0.70 share leaves. The check must pass it: it reads the
# share from the run (frames per second x mean frame), never the 0.60 constant. Declared as the PASS it must produce.
@{
name = 'pace-legit-share-0.70-flatter-frames'
target = 'headless'
expectedExit = 0
expectedKinds = @()
cluster = 'The 60% reason, legit side: a higher share with flatter frames (a legit stand-in)'
collector = "h8's 'pace ...' line must read ok"
changes = @(
  @{ file = 'rts\Net\GameServer.cpp';
     find = @('		float wantedCpuUsage = (curSpeedCtrl == 1) ?  0.60f : 0.75f;
');
     repl = @('		// LEGIT STAND-IN (the 60% check, 3 Oct 2026, ruling 66): the allowance 0.70, with the frames flattened (Game.cpp)
		float wantedCpuUsage = (curSpeedCtrl == 1) ?  0.70f : 0.75f;
') },
  @{ file = 'rts\Game\Game.cpp';
     find = @('		playerHandler.GameFrame(gs->frameNum);
		eventHandler.GameFramePost(gs->frameNum);
');
     repl = @('		playerHandler.GameFrame(gs->frameNum);
		// LEGIT STAND-IN (the 60% check, 3 Oct 2026, ruling 66): the same 20 ms added to every frame - flatter frames
		{
			const spring_time chkT0 = spring_gettime();
			const spring_time chkSpan = spring_time::fromMilliSecs(20);
			while ((spring_gettime() - chkT0) < chkSpan) { }
		}
		eventHandler.GameFramePost(gs->frameNum);
') }
)
}
