# B29 / D4 (26 Sep 2026): "the second in-process game on a different map (LOS map sizes change; the port''s snapshot slots
# survive into game 2 per the review, unverified)". The base sizes every LOS map type from the map at each game''s load
# (LosHandler.cpp:89: mapDims.mapx >> mipLevel, mapy). THIS BUILD keeps the FIRST game''s size for the process''s lifetime:
# the second game (Special Creek 1.0, 16384 x 12288 against Supreme Isthmus v1.7''s 12288 x 12288) gets a LOS map a third
# too narrow along x - units and positions beyond the old width are never in anyone''s line of sight or radar, and the map''s
# own bounds and the LOS map''s disagree.
@{
name = 'B29-los-map-sized-once-at-first-load'
file = 'rts\Sim\Misc\LosHandler.cpp'
target = 'both'
expectedExit = 1
expectedKinds = @('los')   # MEASURED 26 Sep 2026 against pin b2 (quick): the whole second game diverges from its first block, los=60 among the kinds
cluster = 'B29 / D4: the LOS maps sized once at the first load and reused by the second game on a wider map'
collector = 'the second game''s (##2) LOS-dependent records on h1 / h4 / h32 / gui, or the exit-code arm'
find = @('	size = {std::max(1, mapDims.mapx >> mipLevel), std::max(1, mapDims.mapy >> mipLevel)};
')
repl = @('	// ONE FAULT (B29 / D4, 26 Sep 2026): the size taken at the first game''s load and kept for the second game
	{
		static int2 d4FirstSize[LOS_TYPE_COUNT] = {};
		int2& first = d4FirstSize[type_];
		if (first.x == 0)
			first = {std::max(1, mapDims.mapx >> mipLevel), std::max(1, mapDims.mapy >> mipLevel)};
		size = first;
	}
')
}
