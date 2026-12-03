# B7 / C2-DIRECT, IsGodModeEnabled (review row 47, 30 Sep 2026): the switch answered from a copy taken at the first read
# (the S 0 checkpoint); the switches flipped at f=4501 ('cheat 1', 'godmode 3', 'devlua 1', 'editdefs 1') never reach it,
# so the 'dg' column keeps the off values from 4620 on.
@{
name = 'B7-godmode-from-first-read-copy'
file = 'rts\Lua\LuaSyncedRead.cpp'
target = 'headless'
expectedExit = 1
expectedKinds = @('dg')   # MEASURED 30 Sep 2026 (quick, h1): runs-v3/20260930-111015-quick FAIL, kinds chk_results[dg=16] alone
cluster = 'B7 / C2-DIRECT: a direct getter (IsGodModeEnabled) answered from a copy taken at the first read'
collector = 'the ''dg'' column line from the 4620 checkpoint (the switches flip at 4501)'
find = @('int LuaSyncedRead::IsGodModeEnabled(lua_State* L)
{
	lua_pushboolean(L, gs->godMode != 0);
	lua_pushboolean(L, (gs->godMode & GODMODE_ATC_BIT) != 0);
	lua_pushboolean(L, (gs->godMode & GODMODE_ETC_BIT) != 0);
	return 3;
}
')
repl = @('int LuaSyncedRead::IsGodModeEnabled(lua_State* L)
{
	// ONE FAULT (B7 / C2-DIRECT, IsGodModeEnabled, 30 Sep 2026): the switch answered from a copy taken at the first read
	static const int chkCopy = gs->godMode;
	lua_pushboolean(L, chkCopy != 0);
	lua_pushboolean(L, (chkCopy & GODMODE_ATC_BIT) != 0);
	lua_pushboolean(L, (chkCopy & GODMODE_ETC_BIT) != 0);
	return 3;
}
')
}
