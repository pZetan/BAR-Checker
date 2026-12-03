# B19 / N09 (24 Sep 2026): the checker switches the gui leg to the legacy GLSL model drawer from f=1200 to 4400
# ('unitdrawer 0 0'). This build makes that drawer's per-unit model draw (CUnitDrawerGLSL::DrawUnitModel,
# UnitDrawer.cpp:285) abort on the first unit with more than one piece it draws past frame 1200 - a moving-pieces
# model - so the gui leg dies while the legacy path is on; the exit-code arm carries it (no record of the drawer).
@{
name = 'B19-legacy-drawer-dies-on-an-animated-model'
file = 'rts\Rendering\Units\UnitDrawer.cpp'
# 1 Oct 2026 (the operator's ruling 33, the race-detection floor): the fault's trigger - a legacy-path draw of a multi-piece model past
# frame 1200 - fires 2 times per check on the gui leg (BAR's CUS gadget draws every model itself there) but 51701 times on h1,
# 13921 on h4, 13427 on h32, 73797 on hc (the headless legs run the engine's own unit drawer: counters_20260930-222150.txt,
# B19Anim) - 1 - 0.999^51701 = 100% per check on h1 against 0.2% on gui. The headless exe carries the race's floor; the gui
# exe stays as the rendered leg's crash. The worker runs the headless exe in quick mode (h1 aborts at its first such draw).
target = 'both'
expectedExit = 1
expectedKinds = @()   # a crash case: no record kind, the exit-code arm (FAIL-EXIT) carries it
# MEASURED 25 Sep 2026, -Mode check -GuiExe spring-broken.exe against the b1916b pin, runs-v3/20260925-003128-check: the gui leg aborted at f=2000 ('Spring received an ABORT signal', its infolog) - the first legacy-path multi-piece draw came with the queued build ghosts of the held-Shift builder - and the wrapper reported 'gui: FAIL (FAIL-EXIT(-1))', 'LEGS h1/gui: not comparable', OVERALL FAIL after 616 s (the gui process's error box holds until the wrapper's 10-minute limit). expectedExit is the wrapper's exit (1 on any FAIL), the convention of every crash case.
cluster = 'B19 / N09: the legacy (GLSL) model drawer dies drawing a unit whose pieces move, past frame 1200'
collector = 'the exit-code arm of the gui leg (the legacy drawer is switched on there from f=1200 to 4400 while the armies, transports and late Gaia units move their pieces)'
find = @('void CUnitDrawerGLSL::DrawUnitModel(const CUnit* unit, bool noLuaCall) const
{
	RECOIL_DETAILED_TRACY_ZONE;
	if (!noLuaCall && unit->luaDraw && eventHandler.DrawUnit(unit))
		return;

	unit->localModel.Draw();
}
')
repl = @('#include <cstdlib>
#include "Sim/Misc/GlobalSynced.h"
void CUnitDrawerGLSL::DrawUnitModel(const CUnit* unit, bool noLuaCall) const
{
	RECOIL_DETAILED_TRACY_ZONE;
	if (!noLuaCall && unit->luaDraw && eventHandler.DrawUnit(unit))
		return;

	// ONE FAULT (B19 / N09, 24 Sep 2026): the legacy path dies on an animated (multi-piece) model past frame 1200
	if (gs->frameNum > 1200 && unit->localModel.pieces.size() > 1)
		std::abort();

	unit->localModel.Draw();
}
')
}
