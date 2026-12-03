# imported 24 Sep 2026 from <test-session>\broken-builds (the test session's build; same engine source as engine-src, hashes checked);
# expectedExit / expectedKinds rewritten to what the current checker showed when the build was run against it (group A, a-quick-check.tsv).
@{
name='K24-queued-shutdown-after-owner-retirement'
file='rts\Lua\LuaUI.cpp'
target='headless'
expectedExit = 1
expectedKinds = @()
cluster='K24-QUEUE: an actual queued call survives Lua handle retirement during reload'
collector='Require a passing matched control and relevant raw callback loss or exact saved-symbol fault through the queued Shutdown after owner deletion. A stale-subscription failure is not a substitute.'
find=@('DECL_FREE_HANDLER(CLuaUI, luaUI)')
repl=@('#include <functional>
#include <vector>
bool CLuaUI::FreeHandler() {
	std::lock_guard<spring::mutex> lk(m_singleton);
	if (luaUI == nullptr) return false;
	CLuaUI* inst = luaUI;
	luaUI = nullptr;
	// Preserve the reference order: remove subscriptions before Shutdown.
	// KillLua(false) repeats the idempotent removal, then closes the state.
	eventHandler.RemoveClient(inst);
	std::vector<std::function<void()>> pendingCallbacks;
	if (inst->IsValid()) pendingCallbacks.emplace_back([inst]() { inst->Shutdown(); });

	inst->KillLua(false);
	delete inst;
	// ONE FAULT: pending callback retains an owner already closed and deleted.
	for (const auto& callback: pendingCallbacks) callback();
	return true;
}')
}
