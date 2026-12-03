# B18 / N08 (25 Sep 2026): "Game-end statistics texture/UI GL context and separate receiver concurrency ... Isolate
# constructor on non-context worker." The engine's end-game graph box builds its graph-paper texture in its constructor
# on the main thread, which owns the GL context (CEndGameBox::CEndGameBox, EndGameBox.cpp: CBitmap::CreateTexture). THIS
# BUILD builds that texture on a worker thread that has no GL context (a std::thread joined at once): the GL calls made
# there do not reach the context, so the box draws its graph area without its texture. The checker's gui2 leg kills
# team 2 at 380 (the game over), holds the frame at 470 and captures the box from outside; the 'endgraph colours' and
# 'endgraph sat' records of that capture carry it.
@{
name = 'B18-end-game-graph-texture-built-off-the-gl-thread'
file = 'rts\Game\UI\EndGameBox.cpp'
target = 'spring'
expectedExit = 1
expectedKinds = @('endgraph')   # MEASURED: to fill (the gui2 'cap' stream's 'endgraph colours' / 'endgraph sat' lines)
cluster = 'B18 / N08: the end-game graph texture built off the GL thread, the box drawn without it'
collector = "the gui2 leg's 'endgraph' capture at the 470 hold (the box's rectangle: distinct colours and saturated pixels)"
find = @('CEndGameBox::CEndGameBox(const std::vector<unsigned char>& winningAllyTeams)
	: winners(winningAllyTeams)
{
',
'	graphTex = bm.CreateTexture();
}
')
repl = @('#include <thread>
CEndGameBox::CEndGameBox(const std::vector<unsigned char>& winningAllyTeams)
	: winners(winningAllyTeams)
{
',
'	// ONE FAULT (B18 / N08, 25 Sep 2026): the graph texture built on a worker thread that owns no GL context
	{
		std::thread worker([&]() { graphTex = bm.CreateTexture(); });
		worker.join();
	}
}
')
}
