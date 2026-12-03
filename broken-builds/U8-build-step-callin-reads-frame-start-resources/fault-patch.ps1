# Unit 8 idea 1 (the operator's rulings 46 and 48, 1-2 Oct 2026; untrusted_old_notes\ideaforunit8.txt item 1): an in-phase
# synced callin answered out of its serial place. The engine raises AllowUnitBuildStep from CUnit::AddBuildPower between
# its resource check and its spend (Unit.cpp:2008-2018); BAR's tax gadget (game_tax_resource_sharing.lua:262-271) reads
# the team's resources inside that callin, refuses a step the team cannot afford with its tax and spends the tax, so each
# builder's step depends on what the earlier steps of the same frame spent. The checker's scene 'tax-steps'
# (chk3_oracle.lua, 4797-4800: four Gaia builders assisting four Gaia nanoframes, the oracle's own synced
# AllowUnitBuildStep spending and refusing the tax gadget's way, Gaia's metal set each frame so that it runs out between
# the builders) carries the same dependence. THIS BUILD takes the path a parallel unit phase would take with the callin's
# inputs captured at the phase start: CUnitHandler::Update copies every team's resources before the phases, and while
# the engine is inside AllowUnitBuildStep, Spring.GetTeamResources answers from that copy - the callin of every builder
# in the frame sees the resources as they were before the frame's first step. The oracle's refusals then differ (a step
# the serial engine refused is allowed, its tax spent, the engine's own spend after it failing or not), and the S blocks'
# lines part on the nanoframes' build progress and Gaia's metal ('taxstep', the 'u' lines, the team line). The engine's
# own HaveResources / UseResources read the live resources as before; nothing else reads the copy.
@{
name = 'U8-build-step-callin-reads-frame-start-resources'
target = 'headless'
expectedExit = 1
expectedKinds = @('taxstep', 'u')   # MEASURED 2 Oct 2026: (filled from the proof run)
cluster = 'Unit 8 idea 1: the build-step callin answered against the team resources of the frame''s start'
collector = "the S block's 'taxstep' line at 4800 (the callins' answers, the tax, Gaia's metal, the four build progresses) and the nanoframes' 'u' lines (chk3_oracle.lua, the scene of 4797)"
requiredLeg = 'h1'
changes = @(
  @{ file = 'rts\Sim\Units\UnitHandler.cpp';
     find = @('void CUnitHandler::Update()
{
	inUpdateCall = true;

	DeleteUnits();
');
     repl = @('// ONE FAULT (Unit 8 idea 1, the operator''s rulings 46 and 48, 1-2 Oct 2026): every team''s resources captured once
// per frame before the unit phases; while the engine is inside AllowUnitBuildStep (Unit.cpp AddBuildPower),
// Spring.GetTeamResources answers from the capture (LuaSyncedRead.cpp), so a frame''s build-step callins all see the
// resources as they were before the frame''s first step.
std::vector<SResourcePack> chkTeamResSnap;
bool chkInBuildStepCallin = false;
void CUnitHandler::Update()
{
	inUpdateCall = true;

	{
		const int n = teamHandler.ActiveTeams();
		chkTeamResSnap.resize(n);
		for (int i = 0; i < n; i++)
			chkTeamResSnap[i] = teamHandler.Team(i)->res;
	}

	DeleteUnits();
') },
  @{ file = 'rts\Sim\Units\Unit.cpp';
     find = @('			if (!eventHandler.AllowUnitBuildStep(builder, this, step))
				return false;

			/* Note, eventHandler.AllowUnitBuildStep() may have
', '			if (!eventHandler.AllowUnitBuildStep(builder, this, step))
				return false;

			if (!builder->UseResources(resourceUse)) {
', '		if (!eventHandler.AllowUnitBuildStep(builder, this, step))
			return false;

		restTime = 0;
');
     repl = @('			// (the fault: the callin''s resource reads answered from the frame''s capture - see UnitHandler.cpp; the
			// build, repair and reclaim sites alike)
			extern bool chkInBuildStepCallin;
			chkInBuildStepCallin = true;
			const bool chkAllowed = eventHandler.AllowUnitBuildStep(builder, this, step);
			chkInBuildStepCallin = false;
			if (!chkAllowed)
				return false;

			/* Note, eventHandler.AllowUnitBuildStep() may have
', '			extern bool chkInBuildStepCallin;
			chkInBuildStepCallin = true;
			const bool chkAllowed = eventHandler.AllowUnitBuildStep(builder, this, step);
			chkInBuildStepCallin = false;
			if (!chkAllowed)
				return false;

			if (!builder->UseResources(resourceUse)) {
', '		extern bool chkInBuildStepCallin;
		chkInBuildStepCallin = true;
		const bool chkAllowed = eventHandler.AllowUnitBuildStep(builder, this, step);
		chkInBuildStepCallin = false;
		if (!chkAllowed)
			return false;

		restTime = 0;
') },
  @{ file = 'rts\Lua\LuaSyncedRead.cpp';
     find = @('	const int teamID = team->teamNum;

	if (!LuaUtils::IsAlliedTeam(L, teamID))
		return 0;

	switch (luaL_checkstring(L, 2)[0]) {
		case ''m'': {
			lua_pushnumber(L, team->res.metal);
', '		case ''e'': {
			lua_pushnumber(L, team->res.energy);
');
     repl = @('	const int teamID = team->teamNum;

	if (!LuaUtils::IsAlliedTeam(L, teamID))
		return 0;

	// (the fault: inside AllowUnitBuildStep the current resources come from the frame''s capture - see UnitHandler.cpp)
	extern bool chkInBuildStepCallin;
	extern std::vector<SResourcePack> chkTeamResSnap;
	const bool chkSnap = chkInBuildStepCallin && (teamID >= 0) && (size_t(teamID) < chkTeamResSnap.size());

	switch (luaL_checkstring(L, 2)[0]) {
		case ''m'': {
			lua_pushnumber(L, chkSnap? chkTeamResSnap[teamID].metal: team->res.metal);
', '		case ''e'': {
			lua_pushnumber(L, chkSnap? chkTeamResSnap[teamID].energy: team->res.energy);
') }
)
}
