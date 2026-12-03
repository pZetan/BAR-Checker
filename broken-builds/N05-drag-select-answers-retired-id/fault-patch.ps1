# Review row 24, N05 (the operator's rulings 36 and 38, 1 Oct 2026): a unit that dies while selected or in a control group must
# not come back through a drag-select. The engine's way in is CSelectedUnitsHandler::HandleUnitBoxSelection
# (SelectedUnitsHandler.cpp:288): the candidates are the live team lists at the release (unitHandler.GetUnitsByTeam, 309),
# each tested against the box's four planes at its midPos and added with its death dependence (AddUnit, 391). THIS BUILD
# gives the box its own per-team candidate list, fed by the unit handler's creation path (CUnitHandler::AddUnit appends the
# new unit's id and midPos) and never trimmed by the deletion path: a unit that died since its creation is still tested at
# its last listed position (a live unit at its live one) and, inside the box, admitted by id - the retired id comes back
# through the drag-select, and the next consumer that walks the raw set would dereference the empty slot. The checker's
# scene (the operator's ruling 50: after every phase, the synced blocks unchanged): six Gaia solars in the N2-016 pocket
# created at 4797 after the frame's other creations ('box-gaia-late', fixed ids), two of them deleted at 4799 - one inside
# each drag ((2912,10780) and (2912,11020)) - and the gui leg's second box job over the pocket at the END hold
# (chk3_oracle_ui.lua runBoxLate, '#B GUIPERLEG boxlate'): the drags list the survivors on the base ('boxC'/'boxD') and
# the retired ids too under this build; the raw 'boxCunits'/'boxDunits' (Spring.GetUnitsInRectangle, live units) do not move. The selection the box leaves is restored by the job
# (Spring.SelectUnitArray(prev) -> ClearSelected drops the empty slot), so no consumer walks it: the record is the catch.
# Fires: the infolog line '[chk-n05] drag-select answered retired unit <id> at frame <f>' on the gui leg's console, once per
# retired id and drag. The single-click and double-click selections (HandleSingleUnitClickSelection) are as before.
@{
name = 'N05-drag-select-answers-retired-id'
target = 'spring'
expectedExit = 1
expectedKinds = @('boxC', 'boxD')   # MEASURED 2 Oct 2026: (filled from the proof run)
cluster = 'N05: a retired unit answered to a drag-select (the box selection''s own candidate list, fed at creation, never trimmed at deletion)'
collector = "the gui leg's 'boxC' / 'boxD' lines ('#B GUIPERLEG boxlate', chk3_oracle_ui.lua runBoxLate): the engine's raw selection after each drag of the second box, at the END hold"
requiredLeg = 'gui'
needsFullMatrix = $true
changes = @(
  @{ file = 'rts\Game\SelectedUnitsHandler.cpp';
     find = @('void CSelectedUnitsHandler::HandleUnitBoxSelection(const float4& planeRight, const float4& planeLeft, const float4& planeTop, const float4& planeBottom)
{
', '		for (CUnit* u: unitHandler.GetUnitsByTeam(team)) {
			const float4 vec(u->midPos, 1.0f);

			if (vec.dot4(planeRight) >= 0.0f)
				continue;
			if (vec.dot4(planeLeft) >= 0.0f)
				continue;
			if (vec.dot4(planeTop) >= 0.0f)
				continue;
			if (vec.dot4(planeBottom) >= 0.0f)
				continue;

			if (KeyInput::GetKeyModState(KMOD_CTRL) && (selectedUnits.find(u->id) != selectedUnits.end())) {
				RemoveUnit(u);
				continue;
			}

			AddUnit(unit = u);
			numUnits++;
		}
');
     repl = @('// ONE FAULT (review row 24, N05; the operator''s rulings 36 and 38, 1 Oct 2026): the box selection keeps its own per-team
// candidate list - the unit handler''s creation path appends each new unit''s id and midPos (CUnitHandler::AddUnit), the
// deletion path never trims it - and tests that list instead of the live team list: a unit that died since its creation
// is still tested at its listed position and, inside the box, admitted by id.
struct ChkN05BoxRow { int id; float3 pos; };
static std::vector<std::vector<ChkN05BoxRow>> chkN05BoxLists;
void ChkN05BoxListAdd(const CUnit* unit)
{
	if (unit->team < 0)
		return;
	if (chkN05BoxLists.size() <= size_t(unit->team))
		chkN05BoxLists.resize(unit->team + 1);
	chkN05BoxLists[unit->team].push_back({unit->id, float3(unit->midPos)});
}

void CSelectedUnitsHandler::HandleUnitBoxSelection(const float4& planeRight, const float4& planeLeft, const float4& planeTop, const float4& planeBottom)
{
', '		if (chkN05BoxLists.size() <= size_t(team))
			continue;

		for (const ChkN05BoxRow& row: chkN05BoxLists[team]) {
			CUnit* u = unitHandler.GetUnit(row.id);
			const float4 vec((u != nullptr) ? float3(u->midPos) : row.pos, 1.0f);

			if (vec.dot4(planeRight) >= 0.0f)
				continue;
			if (vec.dot4(planeLeft) >= 0.0f)
				continue;
			if (vec.dot4(planeTop) >= 0.0f)
				continue;
			if (vec.dot4(planeBottom) >= 0.0f)
				continue;

			if (u == nullptr) {
				// the retired id, back through the drag-select (the fault''s effect; the live count below is untouched)
				if (selectedUnits.insert(row.id).second)
					LOG_L(L_WARNING, "[chk-n05] drag-select answered retired unit %d at frame %d", row.id, gs->frameNum);
				continue;
			}

			if (KeyInput::GetKeyModState(KMOD_CTRL) && (selectedUnits.find(u->id) != selectedUnits.end())) {
				RemoveUnit(u);
				continue;
			}

			AddUnit(unit = u);
			numUnits++;
		}
') },
  @{ file = 'rts\Sim\Units\UnitHandler.cpp';
     find = @('	maxUnitRadius = std::max(unit->radius, maxUnitRadius);
	return true;
}
');
     repl = @('	maxUnitRadius = std::max(unit->radius, maxUnitRadius);
	{
		// (N05 drag-select build, 1 Oct 2026: the box selection''s candidate list, fed here, never trimmed at deletion)
		extern void ChkN05BoxListAdd(const CUnit* unit);
		ChkN05BoxListAdd(unit);
	}
	return true;
}
') }
)
}
