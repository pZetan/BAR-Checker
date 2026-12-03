# B8 / C2-SCRATCH (24 Sep 2026): the pathing overlay (ShowPathTraversability, on from f=1200 to 4400 on the gui leg)
# updates its texture from the path system on every draw (CPathTexture::Update, Path.cpp:193). This build makes that
# update touch SYNCED state once - the synced heightmap square (0, 0) raised by 1 elmo at the first update past frame
# 1300 - the scratch-aliasing class the review named for the port's overlay; nothing of the overlay itself is
# recorded, the sync arm carries it: the gui leg's 'hm' grid parts from h1's and from its own baseline.
@{
name = 'B8-pathing-overlay-scratch-writes-into-the-synced-heightmap'
file = 'rts\Rendering\Map\InfoTexture\Modern\Path.cpp'
target = 'spring'
expectedExit = 1
expectedKinds = @('heightmap')   # record kinds this build must move, copied from the FAIL line's kinds: part
# MEASURED 25 Sep 2026: -Mode check -GuiExe spring-broken.exe, runs-v3/20260925-0013xx-check against the b68 pin: "gui: FAIL - block 'dump1320-1323|frame: 1320, seed: 20260825' differs [5 differ of 778] kinds: dump1320-1323[heightmap=10]" (the dumpstate's heightmap digest at 1320, the first dump after the overlay's first update past 1300; the 16x16 'hm' samples miss square (0,0)), gui2 PASS, OVERALL FAIL 109.5 s
cluster = 'B8 / C2-SCRATCH: the pathing overlays update writes into synced state (one synced heightmap square), the scratch aliasing the ports review feared'
collector = 'the sync arm: the gui leg''s own synced projection (''hm'' grid, S blocks) parts from its baseline and from h1 (the leg agreement h1/gui) from the first checkpoint after the overlay''s first update past f=1300'
find = @('void CPathTexture::Update()
{
	RECOIL_DETAILED_TRACY_ZONE;
	const MoveDef* md = GetSelectedMoveDef();
	const UnitDef* ud = GetCurrentBuildCmdUnitDef();
')
repl = @('#include "Map/ReadMap.h"
#include "Sim/Misc/GlobalSynced.h"
void CPathTexture::Update()
{
	RECOIL_DETAILED_TRACY_ZONE;
	const MoveDef* md = GetSelectedMoveDef();
	const UnitDef* ud = GetCurrentBuildCmdUnitDef();
	// ONE FAULT (B8 / C2-SCRATCH, 24 Sep 2026): the overlay''s update writes into synced state once, past frame 1300
	{
		static bool chkWrote = false;
		if (!chkWrote && gs->frameNum > 1300 && readMap != nullptr) {
			chkWrote = true;
			readMap->AddHeight(0, 1.0f);
		}
	}
')
}
