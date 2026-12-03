# Review row 97 (30 Sep 2026): the AI half of the C2 finding, the group COUNT read (getGroups). The base answers an AI's
# getGroups from the team's live group handler (SSkirmishAICallbackImpl.cpp skirmishAiCallback_getGroups: gh.GetGroups()).
# THIS BUILD answers the count from a copy taken at the FIRST read and never refreshed - the port's cached view of the
# groups the team has since added. The checker's reading AI (ChkAI, tools\chkai) on team 0 of the SECOND in-process game
# creates a group of its own at its read frames 380 and 560, so the base's count reads 10 at 300-360 and 11 from 380 on
# (MEASURED: the empty group is freed at the handler's next Update and the creation at 560 reuses its slot, see
# tools\chkai\AIExport.c) and this build's 10 at every read: the 'groups=<n>' field of the eighteen 'chkora:ai' console lines
# the widget records in '#B EVPERLEG all' (h1, h4, h32, gui).
@{
name = 'AI-group-count-served-from-the-first-read'
file = 'rts\ExternalAI\SSkirmishAICallbackImpl.cpp'
target = 'both'   # the record exists on the headless legs too: a quick-mode case
expectedExit = 1
expectedKinds = @('Console')   # MEASURED 30 Sep 2026, runs-v3/20260930-182142-quick: h1 'FAIL - block chk_results_ui|#B EVPERLEG all ##3' Console=28 (the AI's 'chkora:ai' lines read groups=10 at every frame from 380 on, the base 11); no other kind moved
cluster = 'AI callback: the group count served to an AI from the copy taken at the first read'
collector = "the second game's eighteen Console lines 'chkora:ai f=<frame> ... groups=<count>' in the '#B EVPERLEG all' block of h1, h4, h32 and gui"
find = @('EXPORT(int) skirmishAiCallback_getGroups(int skirmishAIId, int* groupIds, int maxGroups) {
	const CGroupHandler& gh = uiGroupHandlers[ AI_TEAM_IDS[skirmishAIId] ];
	const std::vector<CGroup>& gs = gh.GetGroups();

	const int numGroups = gs.size();
')
repl = @('EXPORT(int) skirmishAiCallback_getGroups(int skirmishAIId, int* groupIds, int maxGroups) {
	const CGroupHandler& gh = uiGroupHandlers[ AI_TEAM_IDS[skirmishAIId] ];
	const std::vector<CGroup>& gs = gh.GetGroups();

	// ONE FAULT (review row 97, 30 Sep 2026): the group count answered from the copy taken at the first read
	static int chkFirstCount = -1;
	if (chkFirstCount < 0)
		chkFirstCount = gs.size();
	const int numGroups = std::min<int>(chkFirstCount, gs.size());
')
}
