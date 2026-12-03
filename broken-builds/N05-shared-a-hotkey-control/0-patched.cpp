/* This file is part of the Spring engine (GPL v2 or later), see LICENSE.html */


#include "Group.h"
#include "GroupHandler.h"
#include "Game/GlobalUnsynced.h"
#include "Sim/Units/UnitHandler.h"
#include "Sim/Misc/GlobalSynced.h"
#include "System/EventHandler.h"
#include "System/creg/STL_Set.h"
#include "System/float3.h"

#include "System/Misc/TracyDefs.h"

CR_BIND(CGroup, (0, 0))
CR_REG_METADATA(CGroup, (
	CR_MEMBER(id),
	CR_MEMBER(ghIndex),
	CR_MEMBER(units),

	CR_POSTLOAD(PostLoad)
))



// N05a matched scaffold: one ordinary dead group-5 member; IDs only.
// This is an ordered membership-removal fault, not concurrent mutation.
namespace {
constexpr bool n05DelayMembershipErase = false;
struct N05PendingErase { int unitID; int team; int group; int readyFrame; };
std::vector<N05PendingErase> n05PendingErases;
bool n05RetirementUsed = false;
}

void CGroup::PostLoad()
{
	RECOIL_DETAILED_TRACY_ZONE;
	while (!units.empty()) {
		CUnit* unit = unitHandler.GetUnit(*units.begin());

		units.erase(unit->id);
		uiGroupHandlers[ghIndex].SetUnitGroup(unit->id, nullptr);
	}
}

bool CGroup::AddUnit(CUnit* unit)
{
	RECOIL_DETAILED_TRACY_ZONE;
	if (unit->team != ghIndex || unit->noGroup)
		return false;

	units.insert(unit->id);
	uiGroupHandlers[ghIndex].PushGroupChange(id);
	return true;
}

void CGroup::RemoveUnit(CUnit* unit)
{
	RECOIL_DETAILED_TRACY_ZONE;
	if (unit->team != ghIndex)
		return;

	const bool n05Target = !n05RetirementUsed && id == 2 && ghIndex == 0 && unit->isDead;
	if (n05Target) {
		n05RetirementUsed = true;
		n05PendingErases.push_back({unit->id, ghIndex, id, gs->frameNum + 90});
	}
	if (!(n05Target && n05DelayMembershipErase))
		units.erase(unit->id);
	// Preserve the original notification call and its ordering in both builds.
	uiGroupHandlers[ghIndex].PushGroupChange(id);
}

void CGroup::RemoveIfEmptySpecialGroup()
{
	RECOIL_DETAILED_TRACY_ZONE;
	for (auto it = n05PendingErases.begin(); it != n05PendingErases.end();) {
		if (it->team != ghIndex || it->group != id || gs->frameNum < it->readyFrame) {
			++it;
			continue;
		}
		// The focused scene creates no replacement units before this expiry.
		// No CUnit pointer survives retirement in this scaffold.
		units.erase(it->unitID);
		it = n05PendingErases.erase(it);
	}
	if (!units.empty())
		return;

	if (id < CGroupHandler::FIRST_SPECIAL_GROUP)
		return;

	//HACK so Global AI groups do not get erased DEPRECATED
	if (uiGroupHandlers[ghIndex].GetTeam() != gu->myTeam)
		return;

	uiGroupHandlers[ghIndex].RemoveGroup(this);
}

void CGroup::ClearUnits()
{
	RECOIL_DETAILED_TRACY_ZONE;
	assert(!uiGroupHandlers.empty());

	while (!units.empty()) {
		CUnit* unit = unitHandler.GetUnit(*units.begin());
		unit->SetGroup(nullptr);
	}

	uiGroupHandlers[ghIndex].PushGroupChange(id);
}

float3 CGroup::CalculateCenter() const
{
	RECOIL_DETAILED_TRACY_ZONE;
	float3 center;

	if (!units.empty()) {
		for (const int unitID: units) {
			center += (unitHandler.GetUnit(unitID))->pos;
		}
		center /= units.size();
	}

	return center;
}
