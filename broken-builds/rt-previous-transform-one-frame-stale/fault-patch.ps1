# rt (25 Sep 2026), "new 66.txt" comment 6, item 1 / handover C2-CLOCK: "each simulation frame the drawn position steps
# back by up to one frame of motion, then jumps forward ... the smoothing clock restarts when the simulation starts a
# new frame, but the frame shown is still the previous one". The base saves every object's previous transform at the
# start of each sim frame (CGame::SimFrame -> CUnitHandler::UpdatePreFrame -> CSolidObject::UpdatePrevFrameTransform,
# SolidObject.cpp:463-470) and the draw shows mix(previous, current, offset) (WorldObject.h:67, UnitDrawerData.cpp:372).
# THIS BUILD, past frame 600, saves as the previous transform the one from TWO frames back (the last one saved), so the
# first draw after each new sim frame shows the position of two frames ago while the last draw before it showed the one
# of the previous frame: a step back of one frame of motion on every sim frame. The rt leg's 'rt back' set (probes whose
# view x decreased between two consecutive draws) carries it; nothing else is touched.
@{
name = 'rt-previous-transform-one-frame-stale'
file = 'rts\Sim\Objects\SolidObject.cpp'
target = 'spring'
expectedExit = 1
# 1 Oct 2026: re-measured on gui2 after gui4's drop (e7135c23) - the record is the hold's capture class 'view' (MEASURED -Mode check -GuiExe spring-broken.exe, runs-v3/20261001-060925-check: gui2 FAIL - block 'cap|#B CAPPERLEG c2back' differs [3 differ] kinds: cap[view=4 mm=2 mmblob=2 mmicon=2]: 'view c2back at A' -> 'at C' (the endpoint), the same at c2freeze; the endgraph minimap counts 66 -> 63 a knock-on, exit 1). 'rt' was gui4's set.
expectedKinds = @('view')
# MEASURED 25 Sep 2026, -Mode check -GuiExe against the rt-b4 pin: rt FAIL from '#B EV 1200', kinds chk_results_ui[rt=12] - 'rt back'
# (and 'rt behind', 'rt parts') full at EV 1200 and EV 1440 against 'none'; OVERALL FAIL 189.5 s wall.
cluster = 'rt / comment 6 item 1: the drawn position steps back one frame of motion at every sim frame'
collector = "the rt leg's 'rt back' set at EV 1200 and EV 1440 (twelve MoveCtrl probes moving straight east at 3 elmos a frame, read per draw by the widget)"
find = @('void CSolidObject::UpdatePrevFrameTransform()
{
	for (auto& lmp : localModel.pieces) {
		lmp.SavePrevModelSpaceTransform();
	}

	preFrameTra = Transform{ CQuaternion::MakeFrom(GetTransformMatrix(true)), pos };
}
')
repl = @('#include <unordered_map>
// ONE FAULT (rt, 25 Sep 2026): past frame 600 the previous transform saved for the draw is the one from two frames back
static std::unordered_map<const CSolidObject*, Transform> chkLastSavedTransform;
void CSolidObject::UpdatePrevFrameTransform()
{
	for (auto& lmp : localModel.pieces) {
		lmp.SavePrevModelSpaceTransform();
	}

	const Transform cur{ CQuaternion::MakeFrom(GetTransformMatrix(true)), pos };
	if (gs->frameNum > 600) {
		const auto it = chkLastSavedTransform.find(this);
		preFrameTra = (it != chkLastSavedTransform.end()) ? it->second : cur;
	} else {
		preFrameTra = cur;
	}
	chkLastSavedTransform[this] = cur;
}
')
}
