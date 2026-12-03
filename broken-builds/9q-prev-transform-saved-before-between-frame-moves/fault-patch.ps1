    @{ name    = '9q-prev-transform-saved-before-between-frame-moves'
       cluster = '9q - previous transform saved at the wrong phase: the interpolation snapshot (preFrameTra, WorldObject.h:84) holds each unit''s position from the preceding frame''s unit update instead of the start of the current frame (Game.cpp:1752 UpdatePreFrame), so a synced move applied BETWEEN frames (a MoveCtrl teleport while paused) is invisible to it and the first draw after the next frame shows the midpoint of the old and new positions (operator, 16 Sep 2026)'
       collector = 'the ''9q'' lines of ''#B GUIPERLEG 9q'' (chk3_oracle.lua unsynced gadget:DrawWorld, gui leg only): sim and view positions of the test unit (A -> B between frames while paused) and the reference unit (C -> D inside the stepped GameFrame) plus the applied fraction, read on the second draw after one singlestep at capturing offset 0.5; per-leg digest comparison against the embedded baseline. Expected on the base engine: reference view (C+D)/2, test view B; this build: test view (A+B)/2, reference unchanged.'
       file    = 'rts\Sim\Units\UnitHandler.cpp'
       target  = 'spring'    # gui binary only: the readback is on the draw path, the headless legs never draw
       # Two-slot snapshot in ONE translation unit: CUnitHandler::Update (the frame''s unit update, after
       # the GameFrame callin) stashes every active unit''s pos with the frame number, and the next
       # frame''s UpdatePreFrame overwrites the freshly saved preFrameTra.t with that stash when it is
       # exactly one frame old. A between-frame write to pos (the paused teleport) therefore never
       # reaches the snapshot the draw interpolates from. A recycled id or a unit loaded from a save
       # carries no one-frame-old stash and is left alone, so the late Gaia pair and the sv leg are
       # untouched. A plain end-of-frame save is NOT this fault: it would overwrite the snapshot again
       # at the end of the stepped frame, before the draw, and no midpoint would ever show.
       find    = 'void CUnitHandler::UpdatePreFrame()
{
	SCOPED_TIMER("Sim::Unit::UpdatePreFrame");
	inUpdateCall = true;

	for (CUnit* unit : activeUnits) {
		unit->UpdatePrevFrameTransform();
	}

	inUpdateCall = false;
}

void CUnitHandler::Update()
{
	inUpdateCall = true;
'
       repl    = 'static std::vector<float3> chkStash; static std::vector<int> chkStashFrame;
void CUnitHandler::UpdatePreFrame()
{
	SCOPED_TIMER("Sim::Unit::UpdatePreFrame");
	inUpdateCall = true;

	for (CUnit* unit : activeUnits) {
		unit->UpdatePrevFrameTransform();
		if (unit->id >= 0 && unit->id < (int)chkStash.size() && chkStashFrame[unit->id] == gs->frameNum - 1) unit->preFrameTra.t = chkStash[unit->id];
	}

	inUpdateCall = false;
}

void CUnitHandler::Update()
{
	inUpdateCall = true;
	for (CUnit* unit : activeUnits) { if (unit->id >= (int)chkStash.size()) { chkStash.resize(unit->id + 1); chkStashFrame.resize(unit->id + 1, -100); } chkStash[unit->id] = unit->pos; chkStashFrame[unit->id] = gs->frameNum; }
'
       # Run: -Mode check -GuiExe spring-broken.exe (stock headless legs).
       # MEASURED 16 Sep 2026 (build 94.2 s), runs-v3/20260916-144145-check vs control runs-v3/20260916-142940-check:
       # '#B GUIPERLEG 9q' test line view (352.0, 230.6, 8600.0) = (A+B)/2 where the base has (384.0, 227.0,
       # 8600.0) = B; reference line unchanged, view (352.0, 245.9, 8700.0) = (C+D)/2; offset 0.5 on both; every
       # other block identical (767 of 768 on gui); wrapper "gui: FAIL - block 'chk_results|#B GUIPERLEG 9q'
       # differs [1 differ, 0 missing, 0 extra of 768; by stream: chk_results=1] kinds: chk_results[9q=2]";
       # h1/h4/h32/sv/hc/c1/c2 PASS; OVERALL FAIL, exit 1, 104 s wall.
       # MEASURED 16 Sep 2026 (evening) with the gui2 leg: -Mode check -Gui2 -GuiExe spring-broken.exe, runs-v3/20260916-224421-check:
       # the EXTERNAL capture of gui2's held frame classifies the drawn test unit against the game's own screen anchors -
       # '#B CAPPERLEG 9q' line 'view test B' becomes 'view test M' (the A-B midpoint), 'view ref N' unchanged; gui2's own
       # '#B GUIPERLEG 9q' readback moves as on gui; every other block of gui2 identical (56 of 58); the other legs as above.
       expectedKinds = @('9q')   # record kinds this build must move
       sigName = 'GUIPERLEG 9q: test unit view at (A+B)/2 instead of B; reference view (C+D)/2 as on the base' },
