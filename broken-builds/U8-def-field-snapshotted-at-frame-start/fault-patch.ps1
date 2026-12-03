# Unit 8 idea 3 (the operator's ruling 46, 1 Oct 2026; untrusted_old_notes\ideaforunit8.txt item 3): a def field edited by
# synced Lua inside a sim phase (editdefs on) is seen by the simulation too early or too late. The simulation reads
# UnitDef::autoHeal live at every unit's SlowUpdate (Unit.cpp:1099), and synced Lua may write UnitDefs[id].autoHeal while
# editdefs is enabled (LuaUnitDefs.cpp UnitDefNewIndex); the checker's scene 'defedit-midphase' (chk3_oracle.lua, 4797,
# editdefs on since 4501) writes it from AllowUnitCloak - a callin the engine raises inside the SlowUpdate phase, after
# the unit's own heal (SlowUpdateCloak, Unit.cpp:1103) - so in the serial engine the units slow-updated after the writer in
# the same frame's slice read the new value and the ones before it the old. THIS BUILD takes the path a parallel
# SlowUpdate phase would take with the defs captured at the phase start: CUnitHandler::Update copies every def's autoHeal
# into a per-frame table before the phase and SlowUpdate heals from the table, so a write made inside the phase is seen a
# frame late by every unit. The scene's eight damaged Gaia dragon's eyes (armeyes), created at 4797 (the active list's tail: the round's last
# slice slow-updates all eight in one frame, 4799; the raptors' spectre of the first cut is not a def of this game), toggle the value 0 <-> 10 at that slow update and heal from it - on the
# base 0, 10, 0, 10, ... in index order; from the capture all 0 ('defedit' line of the S block of 4800; the 'u' lines carry the
# healths too).
@{
name = 'U8-def-field-snapshotted-at-frame-start'
target = 'headless'
expectedExit = 1
expectedKinds = @('defedit', 'u')   # MEASURED 2 Oct 2026: (filled from the proof run)
cluster = 'Unit 8 idea 3: a def field edited inside a sim phase, read by the phase from a snapshot taken at its start'
collector = "the S block's 'defedit <toggles> <autoHeal> <healths>' line at 4800 and the eyes' 'u' lines (chk3_oracle.lua, the scene of 4797)"
requiredLeg = 'h1'
changes = @(
  @{ file = 'rts\Sim\Units\UnitHandler.cpp';
     find = @('void CUnitHandler::Update()
{
	inUpdateCall = true;

	DeleteUnits();
	UpdateUnitMoveTypes();
');
     repl = @('// ONE FAULT (Unit 8 idea 3, the operator''s ruling 46, 1 Oct 2026): the defs'' autoHeal captured once per frame before the
// unit phases; SlowUpdate heals from the capture (Unit.cpp), so a write to UnitDefs[id].autoHeal made inside a phase''s
// callin is seen a frame late by every unit.
std::vector<float> chkDefAutoHealSnap;
void CUnitHandler::Update()
{
	inUpdateCall = true;

	{
		const auto& defs = unitDefHandler->GetUnitDefsVec();
		chkDefAutoHealSnap.resize(defs.size());
		for (size_t i = 0; i < defs.size(); i++)
			chkDefAutoHealSnap[i] = defs[i].autoHeal;
	}

	DeleteUnits();
	UpdateUnitMoveTypes();
') },
  @{ file = 'rts\Sim\Units\Unit.cpp';
     find = @('	if (health < maxHealth) {
		health += (unitDef->idleAutoHeal * (restTime > unitDef->idleTime));
		health += unitDef->autoHeal;
		health = std::min(health, maxHealth);
	}
');
     repl = @('	if (health < maxHealth) {
		// (the fault: the frame''s capture of the def''s autoHeal, taken in CUnitHandler::Update before the phases)
		extern std::vector<float> chkDefAutoHealSnap;
		health += (unitDef->idleAutoHeal * (restTime > unitDef->idleTime));
		health += ((size_t(unitDef->id) < chkDefAutoHealSnap.size())? chkDefAutoHealSnap[unitDef->id]: unitDef->autoHeal);
		health = std::min(health, maxHealth);
	}
') }
)
}
