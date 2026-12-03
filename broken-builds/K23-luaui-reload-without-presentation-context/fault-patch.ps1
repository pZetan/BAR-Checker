# imported 24 Sep 2026 from <test-session>\broken-builds (the test session's build; same engine source as engine-src, hashes checked);
# expectedExit / expectedKinds rewritten to what the current checker showed when the build was run against it (group A, a-quick-check.tsv).
@{
name = 'K23-luaui-reload-without-presentation-context'
file = 'rts\Lua\LuaUI.cpp'
target = 'spring'
expectedKinds = @()
expectedExit = 1
cluster = 'K23'
collector = 'Exit/stream/error outcomes; retain matching symbols and establish the intended lifetime/context failure from raw engine output. Unrelated failures do not qualify.'
find = @('DECL_LOAD_HANDLER(CLuaUI, luaUI)')
repl = @('bool CLuaUI::LoadHandler() {
	std::lock_guard<spring::mutex> lock(m_singleton);
	if (luaUI != nullptr) return luaUI->IsValid();
	if (!CLuaUI::CanLoadHandler()) return false;
	if (gs != nullptr && gs->frameNum > 0) {
		// ONE FAULT: reload construction runs without the presentation GL context.
		// Join prevents concurrent use of Lua state; this is distinct from K20.
		spring::thread loader([]() { luaUI = new CLuaUI(); });
		loader.join();
	} else {
		luaUI = new CLuaUI();
	}
	if (!luaUI->IsValid()) return false;
	return (luaUI->CollectGarbage(true), true);
}')
}
