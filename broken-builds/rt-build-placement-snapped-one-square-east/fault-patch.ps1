# The real-time leg's input consequences (26 Sep 2026, the fix list's F3c; handover C2-PACING: 'raw protocol/input consequences
# versus a separate performance observation'). The base snaps a build placement to the 16-elmo grid from the clicked ground
# point (GameHelper.cpp Pos2BuildPos: the client''s GUI before the order is sent, the builder''s command AI again on receipt).
# THIS BUILD shifts the GUI''s snapped position one 8-elmo square east past frame 700 (the unsynced call only - the first form
# shifted both sides and the game''s own builds moved the whole sim from L 720 on gui4 and L 960 on gui, measured 26 Sep 2026
# against pin b3, which hides the record''s own catch). The checker''s scene on gui4
# (chk3_oracle_ui.lua, the 705 click: the spectator''s emulated click at (4900, 900) with the solar build option active for
# the held builder; the command the GUI issues is kept at widget:CommandNotify, never sent) then carries another x:
# ''rtorder -247 4904 904'' on the base, further east here.
@{
name = 'rt-build-placement-snapped-one-square-east'
file = 'rts\Game\GameHelper.cpp'
target = 'spring'
expectedExit = 1
expectedKinds = @('order')   # 4 Oct 2026 (the operator): 'rtorder' removed - gui4's record, gone with the gui4 leg on 30 Sep 2026 (e7135c23) after the placement click moved to the gui leg (2dc7a480); the 4 Oct sweep caught the build on gui's 'order' as measured below. MEASURED 30 Sep 2026 (check): runs-v3/20260930-131034-check FAIL, gui '#B GUIPERLEG order' 'order -84 00a01946 0080af45' (x 9832 against 9808, shift=true both) order=2, gui4 EV 840 rtorder=2 ('rtorder' goes with the gui4 leg). 26 Sep 2026 against pin b3 (second form): gui4 EV 840 rtorder=2 alone (the first form, both sides, moved the whole sim from L 720 on gui4 and L 960 on gui)
cluster = 'The real-time leg''s input consequences: a build placement snapped to the wrong square'
collector = 'the gui leg''s ''#B GUIPERLEG order'' line, ''order <cmd> <x> <z> shift=<queue>'' - the first build command the GUI issues for the placement click armed at 3800, kept at widget:CommandNotify (base: order -84 00401946 0080af45 shift=true); gui4''s ''rtorder'' line at EV 840 until 30 Sep 2026 (2dc7a480, e7135c23)'
find = @('float3 CGameHelper::Pos2BuildPos(const BuildInfo& buildInfo, bool synced)
{
	RECOIL_DETAILED_TRACY_ZONE;
	float3 pos;
',
'	pos.y = CGameHelper::GetBuildHeight(pos, buildInfo.def, synced);
	return pos;
}
')
repl = @('#include "Sim/Misc/GlobalSynced.h"
float3 CGameHelper::Pos2BuildPos(const BuildInfo& buildInfo, bool synced)
{
	RECOIL_DETAILED_TRACY_ZONE;
	float3 pos;
',
'	// ONE FAULT (the real-time leg''s input consequences, 26 Sep 2026): past frame 700 the GUI''s snapped position lies one square
	// east (the unsynced call only: the synced re-snap and the game''s own builds keep the true grid)
	if (!synced && gs->frameNum >= 700)
		pos.x += SQUARE_SIZE;
	pos.y = CGameHelper::GetBuildHeight(pos, buildInfo.def, synced);
	return pos;
}
')
}
