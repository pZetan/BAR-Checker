# B11 / C2-VIEW (25 Sep 2026): "Native terrain height versus root/view age". The base copies every synced height change
# into the renderer's own height map, texture, normals and shading by rectangle, up to MAX_UHM_RECTS_PER_FRAME per draw
# update (ReadMap.cpp:490-514: the rectangles processed, the mesh told, the rectangles popped). THIS BUILD processes one
# rectangle fewer than eight heightmap squares deep never (second form, 26 Sep 2026: the first form dropped the last
# rectangle of every batch, and the engine splits one change into several - the wall stayed drawn): a narrow change
# never reaches the renderer - the ground is drawn at the old height while units stand on the new one. The checker's
# 'c2terrain' scene (a wall raised by one call between the camera and a bot) then shows the bot the wall should hide.
@{
name = 'C2-view-last-height-rect-unprocessed'
file = 'rts\Map\ReadMap.cpp'
target = 'spring'
expectedExit = 1
expectedKinds = @('view')   # MEASURED 26 Sep 2026 against pin b2: gui2 'cap|#B CAPPERLEG c2terrain' view=2 (the wall's narrow rectangles dropped, the bot behind it drawn); against pin b3 the same (c2terrain view=2) - the crater line ('mark c2crater') does not move: the crater's change is wider than eight squares and reaches the renderer
cluster = 'C2-VIEW: the last height-map rectangle of a batch never processed - terrain drawn from an older epoch'
collector = "gui2's 'c2terrain' capture ('view c2terrain at ...')"
find = @('	for (int i = 0; i < N; i++) {
		UpdateHeightMapUnsynced(*(unsyncedHeightMapUpdates.begin() + i));
	};
')
repl = @('	// ONE FAULT (B11 / C2-VIEW, 26 Sep 2026, second form): a rectangle fewer than eight heightmap squares deep is popped
	// below but never processed - a narrow change never reaches the renderer (the first form dropped the last
	// rectangle of a batch; MEASURED, the engine splits one change into several and the wall stayed drawn)
	for (int i = 0; i < N; i++) {
		const SRectangle& n11r = *(unsyncedHeightMapUpdates.begin() + i);
		if ((n11r.z2 - n11r.z1) < 8)
			continue;
		UpdateHeightMapUnsynced(n11r);
	};
')
}
