# B12 / N01a (26 Sep 2026): "STOP/Self-D command consequence ... N01a ordinary STOP then SELFD". The base handles the two
# commands in order: STOP clears the queue (CommandAI.cpp:1568 ExecuteStop) and a SELFD given afterwards, even in the same
# sim frame, starts the countdown (:968-971). Comment 5: "Stop means Stop: when Stop and Self-D reach a unit in the same sim
# frame, Stop first, the widget cancels the self-destruct just ordered". THIS BUILD makes the engine itself do that: a SELFD
# given to a unit in the same frame as a STOP is cancelled (the countdown never starts). The checker's scene (chk3_oracle.lua
# 'selfd-in-frame', f=4300 on the normal legs) gives both in one frame and records 'selfd <id> <countdown>' at every checkpoint.
@{
name = 'B12-stop-cancels-selfd-given-in-the-same-frame'
file = 'rts\Sim\Units\CommandAI\CommandAI.cpp'
target = 'both'
expectedExit = 1
expectedKinds = @('selfd')   # MEASURED 26 Sep 2026 against pin b2 (quick): FAIL from EV 4500, selfd=18 among the sim's own kinds (the surviving bot changes the late game)
cluster = 'B12 / N01a: a STOP given in the same frame cancels the SELFD that follows it'
collector = 'the ''selfd <id> <countdown>'' lines of the S blocks (base: 11 down to 1 from 4320, then -1 once the unit is gone)'
find = @('#include "Game/GlobalUnsynced.h"
',
'		case CMD_STOP: {
			ExecuteStop(c);
			return;
		}
',
'		case CMD_SELFD: {
			if (owner->unitDef->canSelfD) {
				if (!(c.GetOpts() & SHIFT_KEY) || commandQue.empty()) {
					if (owner->selfDCountdown != 0) {
')
repl = @('#include "Game/GlobalUnsynced.h"
#include "Sim/Misc/GlobalSynced.h"
#include <unordered_map>
// ONE FAULT (B12 / N01a, 26 Sep 2026): the frame of each unit''s last STOP
static std::unordered_map<int, int> n01LastStopFrame;
',
'		case CMD_STOP: {
			n01LastStopFrame[owner->id] = gs->frameNum;   // ONE FAULT (B12 / N01a)
			ExecuteStop(c);
			return;
		}
',
'		case CMD_SELFD: {
			if (owner->unitDef->canSelfD) {
				// ONE FAULT (B12 / N01a, 26 Sep 2026): a SELFD in the same frame as a STOP is cancelled - the countdown never starts
				{
					const auto it = n01LastStopFrame.find(owner->id);
					if (it != n01LastStopFrame.end() && it->second == gs->frameNum) {
						owner->selfDCountdown = 0;
						return;
					}
				}
				if (!(c.GetOpts() & SHIFT_KEY) || commandQue.empty()) {
					if (owner->selfDCountdown != 0) {
')
}
