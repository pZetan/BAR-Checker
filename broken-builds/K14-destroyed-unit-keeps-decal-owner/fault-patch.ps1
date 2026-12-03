# imported 24 Sep 2026 from <test-session>\broken-builds (the test session's build; same engine source as engine-src, hashes checked);
# expectedExit / expectedKinds rewritten to what the current checker showed when the build was run against it (group A, a-quick-check.tsv).
@{
name = 'K14-destroyed-unit-keeps-decal-owner'
file = 'rts\Rendering\Env\Decals\GroundDecalHandler.cpp'
target = 'spring'
expectedKinds = @()
expectedExit = 1
needsFullMatrix = $true
# (27 Sep 2026: the repeated expectedKinds key removed - a repeated key broke the hashtable literal and the sweep judged this case with the defaults) expectedKinds = @()
cluster = 'K14'
collector = 'Require the intended selection/decal raw mismatch, or a symbol-supported lifetime failure. An unrelated failure does not qualify.'
find = @('void CGroundDecalHandler::RenderUnitDestroyed(const CUnit* unit) {
	if (auto it = unitMinMaxHeights.find(unit->id); it != unitMinMaxHeights.end())
		unitMinMaxHeights.erase(it);

	RemoveSolidObject(unit, nullptr);
}')
repl = @('void CGroundDecalHandler::RenderUnitDestroyed(const CUnit* unit) {
	if (auto it = unitMinMaxHeights.find(unit->id); it != unitMinMaxHeights.end())
		unitMinMaxHeights.erase(it);

	// ONE FAULT: decal owner is not retired when its unit is destroyed.
}')
}
