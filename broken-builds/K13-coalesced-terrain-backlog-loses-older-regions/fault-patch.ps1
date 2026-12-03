# imported 24 Sep 2026 from <test-session>\broken-builds (the test session's build; same engine source as engine-src, hashes checked);
# expectedExit / expectedKinds rewritten to what the current checker showed when the build was run against it (group A, a-quick-check.tsv).
@{
name = 'K13-coalesced-terrain-backlog-loses-older-regions'
file = 'rts\Map\ReadMap.cpp'
target = 'headless'
expectedExit = 1
# 30 Sep 2026 (the operator, question 14 of the same day): the record is the paused END read (C1, commit 81b55417).
# MEASURED runs-v3/20260930-151654-quick: '#B UHMPERLEG 2' uhmt 22 of 25 points and dgu 3 of 3 unequal, 'uhm' as the
# base (36,52); the FIRST game did not show K13 in that run - the whole-map push at 4530 (one rectangle, the
# initialize branch) refreshes every point after the regions lost earlier - so K13 rests on the second game (760
# frames: the terraform at 360 and the fight craters, no whole-map phase).
expectedKinds = @('uhmt', 'dgu')
cluster = 'K13-SKIP: lost dirty regions when presentation consumes a backlog'
collector = 'Require unsynced height differences with synced height/state unchanged. Establish that new updates still progress; do not substitute a complete stalled refresh.'
find = @('	//optimize layout
	unsyncedHeightMapUpdates.Process(firstCall);')
repl = @('	// ONE FAULT: treating a backlog as a replaceable latest view drops older
	// dirty regions. The surviving newest region is still processed normally.
	// Initial map construction is unchanged.
	if (!firstCall) {
		while (unsyncedHeightMapUpdates.size() > 1)
			unsyncedHeightMapUpdates.pop_front();
	}
	//optimize layout
	unsyncedHeightMapUpdates.Process(firstCall);')
}
