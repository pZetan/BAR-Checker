# B16 / N06 (24 Sep 2026; fault moved 25 Sep 2026): with the queue key on and a build placement active the GUI walks
# the selected builders' LIVE order queues on every draw (CGuiHandler::DrawMapStuff, GuiHandler.cpp:3852-3874, the
# queued-build preview: GetOverlapQueued over selectedUnitsHandler.selectedUnits). This build makes THAT walk abort when
# a walked queue holds more than twenty commands, past frame 2000 - the checker's builder keeps a queue about twenty
# long, appended to and trimmed every frame, selected with its dragon's-teeth placement active and InvertQueueKey on
# the gui leg - so the gui leg dies during the window; the exit-code arm carries it.
# 25 Sep 2026: the first form put the abort in DrawMapStuff's POINTEE block (the unit under the cursor with the queue
# key held, GuiHandler.cpp:3730), which the placement branch never reaches - measured PASS against the b16k pin; the
# fault now sits in the preview walk the handover row names.
@{
name = 'B16-held-shift-over-a-long-queue-dies'
file = 'rts\Game\UI\GuiHandler.cpp'
target = 'spring'
expectedExit = 1
expectedKinds = @()   # a crash case: no record kind, the exit-code arm (FAIL-EXIT) carries it
# MEASURED 25 Sep 2026, -Mode check -GuiExe spring-broken.exe against the b16n pin (runs-v3/20260925-133348-check): the gui leg
# died inside the walk - FAIL-EXIT(-1) once the wrapper's 10-minute deadline reaped the fatal-error box, OVERALL FAIL.
# Against b20l and b16m the same build PASSED because the scene's queue was empty (in range, 16-elmo spacing, the nuke
# zone: see the coverage row). expectedExit is the wrapper's exit (1 on any FAIL), the convention of every crash case.
cluster = 'B16 / N06: the GUI dies inside the queued-build preview walk over a selected builder whose queue is longer than twenty, past frame 2000'
collector = 'the exit-code arm of the gui leg (the selected Gaia builder with its build placement active and the queue key on from f=2000 to 4000 while its queue, kept about twenty long, is appended to every frame)'
find = @('void CGuiHandler::DrawMapStuff(bool onMiniMap)
{
',
'						for (const int unitID: selectedUnitsHandler.selectedUnits) {
							const CUnit* su = unitHandler.GetUnit(unitID);
							const CCommandAI* cai = su->commandAI;

							for (const Command& cmd: cai->GetOverlapQueued(c)) {
								buildCommands.push_back(cmd);
							}
						}
')
repl = @('#include <cstdlib>
#include "Sim/Misc/GlobalSynced.h"
void CGuiHandler::DrawMapStuff(bool onMiniMap)
{
',
'						for (const int unitID: selectedUnitsHandler.selectedUnits) {
							const CUnit* su = unitHandler.GetUnit(unitID);
							const CCommandAI* cai = su->commandAI;
							// ONE FAULT (B16 / N06, 25 Sep 2026): the queued-build preview walk dies on a queue longer than twenty, past frame 2000
							if (gs->frameNum > 2000 && cai != nullptr && cai->commandQue.size() > 20)
								std::abort();

							for (const Command& cmd: cai->GetOverlapQueued(c)) {
								buildCommands.push_back(cmd);
							}
						}
')
}
