# The AI half of the C2 finding (26 Sep 2026): "an AI that reads selection or groups through the AI callback". The base
# answers an AI''s getSelectedUnits from the live selection container (AICallback.cpp:1703-1720, selectedUnitsHandler.
# selectedUnits) on the AI''s own ally team. THIS BUILD answers every second read from a copy taken at the read before it -
# the port''s stale copy served to the AI thread. The checker''s reading AI (ChkAI, tools\chkai: the engine''s NullAI plus
# the reads) lives on the local player''s team 0 of the SECOND in-process game from that game''s start script (chk3-run.ps1
# writes its section beside the NullAIs'') and reads at the fixed frames 300, 320, ..., 640 of that game - the checker''s
# group churn selects a different 24-unit slice of team 0 every 10 frames, so consecutive reads see different sets; the AI
# logs 'chkora:ai f=<frame> sel=<n> <id>:g<group> ... groups=<n>', which the widget records as a Console line of its
# aggregated per-leg block ('#B EVPERLEG all', sorted: content and count, no delivery frame) on h1, h4, h32 and gui alike.
@{
name = 'AI-selection-read-served-from-a-stale-copy'
file = 'rts\ExternalAI\AICallback.cpp'
target = 'both'   # (26 Sep 2026) the record exists on the headless legs too: a quick-mode case
expectedExit = 1
expectedKinds = @()   # MEASURED 26 Sep 2026 against pin b3 (quick, twice: runs 20260926-221858 and -231029): FAIL-EXIT(-1003) - the leg runs both games to their ends (the second game''s eighteen read lines present, ''user exited to system'' at 760) and the process exits with EXIT_CODE_CRASHED at shutdown, no crash text in the infolog; its ''#B EVPERLEG all'' block of the second game differs from the baseline''s (the read at 320 carries the 300 selection) - a FAIL-EXIT case, no record kinds declared
cluster = 'AI callback: the selection served to an AI from a stale copy'
collector = 'the second game''s eighteen Console lines ''chkora:ai f=<frame> sel=<n> ...'' in the ''#B EVPERLEG all'' block of h1, h4, h32 and gui'
find = @('int CAICallback::GetSelectedUnits(int* unitIds, int unitIds_max)
{
	verify();
	int a = 0;

	// check if the allyteam of the player running
	// the AI lib matches the AI''s actual allyteam
	if (gu->myAllyTeam == teamHandler.AllyTeam(team)) {
		const auto& selUnits = selectedUnitsHandler.selectedUnits;
')
repl = @('int CAICallback::GetSelectedUnits(int* unitIds, int unitIds_max)
{
	verify();
	int a = 0;

	// check if the allyteam of the player running
	// the AI lib matches the AI''s actual allyteam
	if (gu->myAllyTeam == teamHandler.AllyTeam(team)) {
		// ONE FAULT (the AI half of the C2 finding, 26 Sep 2026): every second read answered from the copy taken at the read before
		static std::vector<int> aiSelCopy;
		static int aiSelReads = 0;
		if ((aiSelReads++ % 2) == 0)
			aiSelCopy.assign(selectedUnitsHandler.selectedUnits.begin(), selectedUnitsHandler.selectedUnits.end());
		const auto& selUnits = aiSelCopy;
')
}
