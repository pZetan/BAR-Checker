# B4 / K18 (25 Sep 2026): "A running display must not regress to an older whole back buffer ... Saved 15 backward
# observations". The base draws every main-loop iteration and swaps (SpringApp.cpp:889-897: activeController->Draw(), then
# globalRendering->SwapBuffers). THIS BUILD skips the draw on every seventh iteration once the game runs and swaps anyway:
# with double buffering the buffer brought to the front is the one drawn two iterations earlier - an OLDER whole frame shown
# after a newer one. The checker's gui2 widget draws a per-draw counter strip and the wrapper samples the window every
# 16 ms of wall time, recording backward steps of the counter ('k18 backward <n>', 0 on the base) against a sample floor;
# a skipped draw shows as a lower counter whenever a sample lands on it (a chance catch sized by the floor).
@{
name = 'K18-older-back-buffer-presented'
file = 'rts\System\SpringApp.cpp'
target = 'spring'
expectedExit = 1
expectedKinds = @('k18')   # MEASURED: to fill (the gui2 cap stream's 'k18 backward <n>' line)
cluster = 'B4 / K18: an older whole back buffer presented - every seventh iteration swapped without a draw'
collector = "the gui2 leg's display sampler ('k18 backward', the k18-samples floor)"
find = @('	auto lock = CLoadLock::GetUniqueLock();
	swap = (retc && activeController != nullptr && activeController->Draw());
')
repl = @('	auto lock = CLoadLock::GetUniqueLock();
	// ONE FAULT (B4 / K18, 25 Sep 2026): every seventh iteration once the game runs, no draw - the swap brings back the
	// buffer drawn two iterations ago, an older whole frame after a newer one
	static unsigned int k18iter = 0;
	if (retc && activeController != nullptr && game != nullptr && (++k18iter % 7) == 0)
		swap = true;
	else
		swap = (retc && activeController != nullptr && activeController->Draw());
')
}
