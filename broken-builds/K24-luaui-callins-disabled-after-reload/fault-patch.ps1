# imported 24 Sep 2026 from <test-session>\broken-builds (the test session's build; same engine source as engine-src, hashes checked);
# expectedExit / expectedKinds rewritten to what the current checker showed when the build was run against it (group A, a-quick-check.tsv).
@{
name='K24-luaui-callins-disabled-after-reload'
file='rts\Lua\LuaUI.cpp'
target='headless'
expectedExit = 1
expectedKinds = @('pc', 'u', 'cmd')
cluster='K24: LuaUI callback discovery loses every subscription after reload'
collector='Original h1 EV stream after reload1400 must disappear while the engine completes. Both registration paths use virtual HasCallIn. No thread/lifetime fault is added.'
find=@('	return CLuaHandle::HasCallIn(L, name);')
repl=@('	return (gs->frameNum > 1300) ? false : CLuaHandle::HasCallIn(L, name);')
}
