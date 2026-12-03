# imported 24 Sep 2026 from <test-session>\broken-builds (the test session's build; same engine source as engine-src, hashes checked);
# expectedExit / expectedKinds rewritten to what the current checker showed when the build was run against it (group A, a-quick-check.tsv).
@{
name = 'K12-box-selection-keeps-initial-unit-view'
file = 'rts\Game\SelectedUnitsHandler.cpp'
target = 'spring'
expectedExit = 1
needsFullMatrix = $true
expectedKinds = @('boxA', 'boxB')
cluster = 'K12'
collector = 'Require the intended selection/decal raw mismatch, or a symbol-supported lifetime failure. An unrelated failure does not qualify.'
find = @('CSelectedUnitsHandler selectedUnitsHandler;','void CSelectedUnitsHandler::Init(unsigned numPlayers)
{','void CSelectedUnitsHandler::Draw()
{','		for (CUnit* u: unitHandler.GetUnitsByTeam(team)) {
			const float4 vec(u->midPos, 1.0f);')
repl = @('CSelectedUnitsHandler selectedUnitsHandler;
namespace {
	std::vector<int> rememberedSelectionIds;
	bool selectionViewInitialized = false;
}
','void CSelectedUnitsHandler::Init(unsigned numPlayers)
{
	rememberedSelectionIds.clear();
	selectionViewInitialized = false;','void CSelectedUnitsHandler::Draw()
{
	// ONE FAULT: retain the initial rendered view for later box selection.
	// Keep ids, not pointers, so this cannot manufacture a lifetime fault.
	if (!selectionViewInitialized) {
		for (int team = 0; team < teamHandler.ActiveTeams(); ++team)
			for (const CUnit* unit : unitHandler.GetUnitsByTeam(team))
				rememberedSelectionIds.push_back(unit->id);
		selectionViewInitialized = true;
	}
','		for (CUnit* u: unitHandler.GetUnitsByTeam(team)) {
			if (std::find(rememberedSelectionIds.begin(), rememberedSelectionIds.end(), u->id) == rememberedSelectionIds.end()) continue;
			const float4 vec(u->midPos, 1.0f);')
}
