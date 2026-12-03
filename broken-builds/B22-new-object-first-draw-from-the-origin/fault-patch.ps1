# B22 (24 Sep 2026, new 66.txt comment 6): a new unit drawn collapsed or at the map origin on its first draw. The base
# copies every position change of an object's CREATION frame into its previous-frame transform (CSolidObject::Move ->
# CondUpdatePrevTransform, SolidObject.cpp:157/453-462), so a unit created inside a frame is drawn at its spot at once
# (GetDrawPos interpolates preFrameTra.t -> pos by the frame time offset, WorldObject.h:67); from the next sim frame on
# CUnitHandler::UpdatePreFrame refreshes it anyway (UnitHandler.cpp:436). This build skips the creation-frame copy
# past frame 200: a unit created then keeps the default previous transform (the origin) until the next sim frame,
# and every draw before that - the checker's '9r' capture of the held single-stepped frame at offset 0.5 - shows it
# halfway to the origin instead of at E. Units created before 200 (the gui2 population, the 9q pair, F) are untouched.
@{
name = 'B22-new-object-first-draw-from-the-origin'
file = 'rts\Sim\Objects\SolidObject.cpp'
target = 'spring'
expectedExit = 1
expectedKinds = @('view')   # record kinds this build must move, copied from the FAIL line's kinds: part
# MEASURED 24 Sep 2026, -Mode check -GuiExe spring-broken.exe (stock headless legs), runs-v3/20260924-235836-check against the
# b29b pin: "gui2: FAIL - block 'cap|#B CAPPERLEG 9r' differs [1 differ, 0 missing, 0 extra of 64; by stream: cap=1] kinds:
# cap[view=2]", OVERALL FAIL 115.6 s: 'view 9r at C,X' (E missing) against the base's 'view 9r at A,C,X'. A first run with the
# 9q measure (y-median halves by nearest x, E and F on one screen column) had read 'A' from F's pixels alone: OVERALL PASS,
# the finding that gave 9r its own measure.
cluster = 'B22: a new object''s first draw comes from a stale (origin) previous transform'
collector = 'the ''view'' lines of gui2''s ''#B CAPPERLEG 9r'' block (the external capture of the held frame after the step: north cluster = the unit created inside that frame, classified against A=M=B; base ''view clusters 2'' / ''view test A'' / ''view ref C'')'
find = @('	// copy every transformation happening on the creation frame
	// into PrevFrameTransform state
	// skip otherwise
	if likely(creationFrame != gs->frameNum)
		return;
')
repl = @('	// copy every transformation happening on the creation frame
	// into PrevFrameTransform state
	// skip otherwise
	// ONE FAULT (B22, 24 Sep 2026): past frame 200 the creation-frame copy is skipped, so an object created inside a
	// frame keeps the default (origin) previous transform until the next sim frame''s UpdatePreFrame
	if ((creationFrame != gs->frameNum) || (gs->frameNum > 200))
		return;
')
}
