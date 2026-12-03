# The AI half of the C2 finding (26 Sep 2026): "an AI that reads selection or groups through the AI callback". The base
# answers an AI''s Unit_getGroup from the unit''s live group (AICallback.cpp GetUnitGroup: unit->GetGroup()). THIS BUILD
# answers it from a per-unit copy taken at the FIRST read of that unit and never refreshed - the port''s cached view of a
# group that the player changed since. The checker''s reading AI (ChkAI, tools\chkai) on the local player''s team 0 of the
# SECOND in-process game (from that game''s start script) reads the groups of the selected units at the fixed frames 300,
# 320, ..., 640 of that game; the checker''s group churn regroups the first twelve units of each 24-unit slice every 10
# frames with gid = floor(f/10) % 3 over four rotating slices, so a unit''s group cycles every 40 frames and a later read
# of the same unit shows the live group on the base and the first-read copy here.
@{
name = 'AI-group-read-served-from-the-first-read'
file = 'rts\ExternalAI\AICallback.cpp'
target = 'both'   # (26 Sep 2026) the record exists on the headless legs too: a quick-mode case
expectedExit = 1
expectedKinds = @('Console')   # MEASURED 26 Sep 2026 against pin b3 (quick, run 20260926-222208 h1): FAIL '#B EVPERLEG all ##3' with Console=34 (the second game''s read lines: a unit''s first-read group repeated)
cluster = 'AI callback: a unit''s group served to an AI from the copy taken at the first read'
collector = 'the second game''s eighteen Console lines ''chkora:ai f=<frame> sel=<n> <id>:g<group> ...'' in the ''#B EVPERLEG all'' block of h1, h4, h32 and gui'
find = @('#include <vector>
',
'int CAICallback::GetUnitGroup(int unitId)
{
	const CUnit* unit = GetMyTeamUnit(unitId);

	if (unit == nullptr)
		return -1;

	const CGroup* group = unit->GetGroup();

	if (group != nullptr)
		return group->id;

	return -1;
}
')
repl = @('#include <vector>
#include <unordered_map>
',
'int CAICallback::GetUnitGroup(int unitId)
{
	const CUnit* unit = GetMyTeamUnit(unitId);

	if (unit == nullptr)
		return -1;

	// ONE FAULT (the AI half of the C2 finding, 26 Sep 2026): the group answered from a copy taken at this unit''s first read
	static std::unordered_map<int, int> aiGroupCopy;
	const auto it = aiGroupCopy.find(unitId);
	if (it != aiGroupCopy.end())
		return it->second;

	const CGroup* group = unit->GetGroup();
	const int gid = (group != nullptr) ? group->id : -1;
	aiGroupCopy[unitId] = gid;
	return gid;
}
')
}
