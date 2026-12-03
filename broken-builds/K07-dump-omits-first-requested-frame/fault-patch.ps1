# imported 24 Sep 2026 from <test-session>\broken-builds (the test session's build; same engine source as engine-src, hashes checked);
# expectedExit / expectedKinds rewritten to what the current checker showed when the build was run against it (group A, a-quick-check.tsv).
@{
name = 'K07-dump-omits-first-requested-frame'
file = 'rts\System\Sync\DumpState.cpp'
target = 'headless'
expectedExit = 1
expectedKinds = @('relMidPos', 'midPos')
cluster = 'K07: independent value/timing obligation'
collector = 'Require the intended raw field/window difference; unrelated failures do not qualify this case.'
find = @('	// check if the CURRENT frame lies within the bounds
	if (gs->frameNum < gMinFrameNum)
		return;
	if (gs->frameNum > gMaxFrameNum)
		return;
	if ((gs->frameNum % gFramePeriod) != 0)
		return;


	#define DUMP_MATH_CONST')
repl = @('	// ONE FAULT: requested range begins one frame late.
	// State and later dump frames are unchanged.
	if (gs->frameNum == gMinFrameNum) return;
	// check if the CURRENT frame lies within the bounds
	if (gs->frameNum < gMinFrameNum)
		return;
	if (gs->frameNum > gMaxFrameNum)
		return;
	if ((gs->frameNum % gFramePeriod) != 0)
		return;


	#define DUMP_MATH_CONST')
}
