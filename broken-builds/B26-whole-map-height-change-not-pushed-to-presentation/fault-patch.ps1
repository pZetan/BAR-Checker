# B26 (24 Sep 2026): the whole-map height change. A whole-map synced height change takes the 'initialize' branch of
# CReadMap::UpdateHeightMapSynced (ReadMap.cpp:522), the branch the map's construction uses (Initialize, :407), and
# pushes the whole-map rectangle to the presentation side without the LOS check (:542); the crater-sized changes the
# legs make otherwise never reach that branch. The checker's 'whole-map-heights' phase (chk3_oracle.lua, f=4530:
# Spring.AdjustHeightMap over the whole map, +1) exercises it once, late and isolated.
# The fault: the branch still recomputes the synced maps but never pushes the rectangle once the game has started
# (gs->frameNum > 0); the construction-time push is unchanged (frameNum is -1 at map load: GlobalSynced::ResetState;
# the savegame leg's map is built before the save restores the frame, Game.cpp:378 vs :465), so every leg loads
# normally and only the in-game whole-map change is lost on the presentation side.
@{
name = 'B26-whole-map-height-change-not-pushed-to-presentation'
file = 'rts\Map\ReadMap.cpp'
target = 'both'
expectedExit = 1
expectedKinds = @('uhm', 'uhmt', 'pick', 'cam')   # record kinds this build must move, copied from the FAIL line's kinds: part
# MEASURED 24 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260924-212953-quick against the
# B23 pin (baseline runs-v3/20260924-211546-baseline, checked by 20260924-211945-check): the unsynced grid stays at the
# pre-4530 heights from PERLEG 4560 on (the raw uhm/uhmt lines at 4560-4800 all differ; the wrapper compares them from
# 4680, the first checkpoint after the synced change at 4560 under its quiet-window rule); the pick lines' ground points
# (R1-015, from the unsynced heightmap) and the pick block's ground-following 'cam' line move with it. Wrapper: "QUICK
# (incomplete): FAIL - block 'chk_results_ui|#B GUIPERLEG pick' differs [4 differ, 0 missing, 0 extra of 780; by stream:
# chk_results=3 chk_results_ui=1] kinds: chk_results[uhm=10 uhmt=10] chk_results_ui[pick=40 cam=2]", exit 1, 87.2 s.
# Control: the pin's own plain check (PASS 115.1 s) and its paused check (PASS, 14 of 14 windows).
cluster = 'B26: whole-map synced height change lost on the presentation side (the initialize branch)'
collector = 'the uhm/uhmt lines of the #B PERLEG blocks from 4680 (the synced hm/hmt lines move at 4560, the unsynced copies must follow once the wrapper compares them again); the gui leg''s pick lines at 4561'
find = @('	// push the unsynced update; initial one without LOS check
	if (initialize) {
		unsyncedHeightMapUpdates.push_back(cornerRect);
	} else {')
repl = @('	// push the unsynced update; initial one without LOS check
	// ONE FAULT (B26, 24 Sep 2026): a whole-map synced height change during the game takes this branch
	// again, updates the synced maps, and is never pushed to the presentation side; the construction-time
	// push (frameNum <= 0) is unchanged.
	if (initialize) {
		if (gs->frameNum <= 0) unsyncedHeightMapUpdates.push_back(cornerRect);
	} else {')
}
