# Unit 8 idea 4 (the operator's ruling 46, 1 Oct 2026; untrusted_old_notes\ideaforunit8.txt item 4), the second half: pool
# worker threads with flush-to-zero and denormals-are-zero set (MXCSR bits 15 and 6) while the main thread keeps the
# engine's mode (streflop_init<Simple>; good_fpu_control_registers checks the main thread only). Synced work runs on the
# workers (GroundMoveSystem's for_mt over every ground unit, the bounding volumes, the projectile and LOS updates). A
# denormal produced or consumed by that work on a worker is flushed to zero there and kept on the main thread (h1 runs
# the loops on the main thread: WorkerThreadCount 1), so the legs part on the first record that carries one. The idea's
# own note: "if the FTZ/DAZ build passes, the class is uncovered until the game produces denormal values in pool-run
# synced maths" - a pass is then the evidence that the checker's game produces none in that work.
# 3 Oct 2026 (the operator's rulings 59, 63, 65 and 67): the checker's game produced none (tools\fp-units: no DE / UE on
# any leg but h8), so the second game now holds the trigger - the reverse-brake scene of chk3_oracle.lua (twelve Gaia
# armck braking a reverse speed to zero while they turn, from 721): six of them brake into the subnormal range at
# 726-727 in the engine's own braking code (CalcSpeedVectorExclGravity / SetSpeed), and a worker that flushes stores
# |speed| 0 where the main thread keeps ~1e-22, then a different vector the next frame. Its record: '#B FTZ 736'.
@{
name = 'U8-pool-worker-ftz-daz'
file = 'rts\System\Threading\ThreadPool.cpp'
target = 'headless'
expectedExit = 1
expectedKinds = @('v')   # MEASURED 3 Oct 2026: runs-v3/20261003-052549, -053116, -053641, -054205, -054725-check: FAIL on h4 and h32 '#B FTZ 736' in 5 of 5 (v lines h4/h32: 26/38, 42/42, 34/42, 22/26, 26/30; gui runs the stock spring.exe in this headless case)
cluster = 'Unit 8 idea 4: the pool workers flush denormals to zero while the main thread keeps them'
collector = "the second game's '#B FTZ 736' (the reverse-brake scene's velocities) of the headless legs with pool workers (h4, h32) against their baselines and the leg agreement h1/h4, h1/h32"
requiredLeg = 'h4'
needsFullMatrix = $true
find = @('#include <utility>
#include <functional>
#include <cinttypes>
', 'static void WorkerLoop(int tid, bool async)
{
	assert(tid != 0);
	SetThreadNum(tid);
	SetInMultiThreadedSection(true);
')
repl = @('#include <utility>
#include <functional>
#include <cinttypes>
#include <xmmintrin.h>
', 'static void WorkerLoop(int tid, bool async)
{
	assert(tid != 0);
	SetThreadNum(tid);
	SetInMultiThreadedSection(true);
	// ONE FAULT (Unit 8 idea 4, the operator''s ruling 46, 1 Oct 2026): this pool worker flushes denormals to zero (FTZ,
	// MXCSR bit 15) and reads denormal operands as zero (DAZ, bit 6) for the whole of its life; the main thread keeps the
	// engine''s mode and its per-frame FPU check never looks here.
	_mm_setcsr(_mm_getcsr() | 0x8040);
')
}
