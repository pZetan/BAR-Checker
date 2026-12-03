# Unit 8 idea 4 (the operator's ruling 46, 1 Oct 2026; untrusted_old_notes\ideaforunit8.txt item 4): pool worker threads run
# synced maths in a different floating-point environment from the main thread. The engine initialises the main thread's
# FPU (streflop_init<Simple>, SpringApp.cpp:416/437) and checks it every frame (good_fpu_control_registers, Game.cpp), but
# a pool worker (ThreadPool.cpp WorkerLoop) is never initialised or checked: it keeps the OS's default. Synced work runs on
# the workers - GroundMoveSystem's for_mt over every ground unit's traversal plan and position, the unit bounding volumes,
# the projectile and LOS updates (grep for_mt in rts/Sim). THIS BUILD sets the rounding mode of every pool worker to
# round-down at the worker's start (the main thread untouched: R1-086-sim-rounding-mode-changed covers that one), so the
# workers' synced float results differ from the main thread's. Legs with workers (h4: 4, h32: 32, gui, hc, c2) drift from
# their baselines and from h1 (WorkerThreadCount 1: no worker, the main thread runs the loops) - the leg agreement h1/h4
# and h1/h32 parts on the first synced float record.
@{
name = 'U8-pool-worker-rounding-mode-down'
file = 'rts\System\Threading\ThreadPool.cpp'
target = 'headless'
expectedExit = 1
expectedKinds = @('u')   # MEASURED 1 Oct 2026: (filled from the proof run)
cluster = 'Unit 8 idea 4: the pool workers'' floating-point rounding mode differs from the main thread''s'
collector = 'the S/U/SD/UD records of every leg with pool workers (h4, h32, gui, hc, c2) against their baselines and the leg agreement h1/h4, h1/h32'
requiredLeg = 'h4'
needsFullMatrix = $true
find = @('static void WorkerLoop(int tid, bool async)
{
	assert(tid != 0);
	SetThreadNum(tid);
	SetInMultiThreadedSection(true);
')
repl = @('static void WorkerLoop(int tid, bool async)
{
	assert(tid != 0);
	SetThreadNum(tid);
	SetInMultiThreadedSection(true);
	// ONE FAULT (Unit 8 idea 4, the operator''s ruling 46, 1 Oct 2026): this pool worker rounds toward minus infinity for
	// the whole of its life; the main thread keeps round-to-nearest (streflop_init<Simple>) and its per-frame FPU check
	// never looks here.
	streflop::fesetround(streflop::FE_DOWNWARD);
')
}
