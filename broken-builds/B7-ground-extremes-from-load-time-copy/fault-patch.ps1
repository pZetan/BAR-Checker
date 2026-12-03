# B7 / C2-DIRECT (24 Sep 2026): Spring.GetGroundExtremes' current min/max heights are answered from the values
# taken at load (a copy) instead of the live ones; the two are equal until the terrain changes, so nothing moves
# before the first height change and the whole-map change at f=4530 (+1 everywhere) parts them for good.
@{
name = 'B7-ground-extremes-from-load-time-copy'
file = 'rts\Lua\LuaSyncedRead.cpp'
target = 'headless'
expectedExit = 1
expectedKinds = @('dg')   # record kinds this build must move, copied from the FAIL line's kinds: part
# MEASURED 24 Sep 2026: -Mode quick, runs-v3/20260924-2256xx-quick against the b7fix pin: "QUICK (incomplete): FAIL - block 'chk_results|#B S 420' differs [160 differ, 0 missing, 0 extra of 780] kinds: chk_results[dg=320]", exit 1, 86.2 s: the current extremes part from the copy at the first checkpoint after the f=360 terraform
cluster = 'B7 / C2-DIRECT: a direct getter (GetGroundExtremes) answered from a copy taken at load instead of the live state'
collector = 'the ''dg'' column line of every checkpoint (synced S blocks and unsynced U blocks): the current min/max heights part from the live ones once the terrain changed (the terraform at f=360 if it moves an extreme; the whole-map change at f=4530 moves both by one)'
find = @('	lua_pushnumber(L, readMap->GetCurrMinHeight());
	lua_pushnumber(L, readMap->GetCurrMaxHeight());
')
repl = @('	// ONE FAULT (B7 / C2-DIRECT, 24 Sep 2026): the current extremes answered from the load-time copy
	lua_pushnumber(L, readMap->GetInitMinHeight());
	lua_pushnumber(L, readMap->GetInitMaxHeight());
')
}
