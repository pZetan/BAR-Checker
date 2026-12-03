# B7 / C2-DIRECT, IsEditDefsEnabled (review row 49, 30 Sep 2026): the switch answered from a copy taken at the first read
# (the S 0 checkpoint); the switches flipped at f=4501 ('cheat 1', 'godmode 3', 'devlua 1', 'editdefs 1') never reach it,
# so the 'dg' column keeps the off values from 4620 on.
@{
name = 'B7-editdefs-from-first-read-copy'
file = 'rts\Lua\LuaSyncedRead.cpp'
target = 'headless'
expectedExit = 1
expectedKinds = @('dg')   # MEASURED 30 Sep 2026 (quick, h1): runs-v3/20260930-111408-quick FAIL, kinds chk_results[dg=16] alone
cluster = 'B7 / C2-DIRECT: a direct getter (IsEditDefsEnabled) answered from a copy taken at the first read'
collector = 'the ''dg'' column line from the 4620 checkpoint (the switches flip at 4501)'
find = @('int LuaSyncedRead::IsEditDefsEnabled(lua_State* L)
{
	lua_pushboolean(L, gs->editDefsEnabled);
	return 1;
}
')
repl = @('int LuaSyncedRead::IsEditDefsEnabled(lua_State* L)
{
	// ONE FAULT (B7 / C2-DIRECT, IsEditDefsEnabled, 30 Sep 2026): the switch answered from a copy taken at the first read
	static const bool chkCopy = gs->editDefsEnabled;
	lua_pushboolean(L, chkCopy);
	return 1;
}
')
}
