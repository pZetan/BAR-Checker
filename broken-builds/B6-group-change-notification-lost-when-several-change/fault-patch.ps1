# B6 / G01 (24 Sep 2026): the group handler collects the groups changed since the last main-loop iteration and
# notifies Lua of each at CGroupHandler::Update (GroupHandler.cpp:48-70). This build drops the LAST notification of an
# iteration whenever two or more groups changed in it (a badge shared between the changes), past frame 120: the port's
# flap ('two fewer GroupChanged in gui2's frame-180 block, 1 run in 7') made deterministic and frequent by the churn
# sized in B6 - about ten groups change per tick on gui2, two per tick on the gui leg.
@{
name = 'B6-group-change-notification-lost-when-several-change'
file = 'rts\Game\UI\Groups\GroupHandler.cpp'
target = 'spring'
expectedExit = 1
expectedKinds = @('GroupChanged')   # record kinds this build must move, copied from the FAIL line's kinds: part
# MEASURED 25 Sep 2026: -Mode check -GuiExe spring-broken.exe (stock headless legs), runs-v3/20260925-001044-check against the b68 pin (baseline 20260925-000103): "gui: FAIL - block 'chk_results_ui|#B EVNET 180' differs [25 differ of 778] kinds: chk_results_ui[GroupChanged=149]", "gui2: FAIL - block 'chk_results_ui|#B EVNET 240' differs [2 differ of 64] kinds: chk_results_ui[GroupChanged=97]", OVERALL FAIL 115.6 s
cluster = 'B6 / G01: one GroupChanged notification lost whenever two or more groups changed in one main-loop iteration'
collector = 'the GroupChanged lines of the EVNET blocks on gui2 (the churn of 121-170 and 241-290 changes about ten groups per tick: one lost per Update) and on the gui leg (two groups per tick); the ''grp'' lines are untouched'
find = @('void CGroupHandler::Update()
{
	RECOIL_DETAILED_TRACY_ZONE;
',
'		for (int i: grpChg) {
			eventHandler.GroupChanged(i);
		}
')
repl = @('#include "Sim/Misc/GlobalSynced.h"
void CGroupHandler::Update()
{
	RECOIL_DETAILED_TRACY_ZONE;
',
'		// ONE FAULT (B6 / G01, 24 Sep 2026): past frame 120, when two or more groups changed in this iteration,
		// the last one''s notification is lost
		const size_t chkN = (gs->frameNum > 120 && grpChg.size() >= 2) ? (grpChg.size() - 1) : grpChg.size();
		for (size_t chkK = 0; chkK < chkN; chkK++) {
			eventHandler.GroupChanged(grpChg[chkK]);
		}
')
}
