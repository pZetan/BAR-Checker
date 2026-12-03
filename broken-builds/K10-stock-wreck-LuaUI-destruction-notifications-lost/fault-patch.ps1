# imported 24 Sep 2026 from <test-session>\broken-builds (the test session's build; same engine source as engine-src, hashes checked);
# expectedExit / expectedKinds rewritten to what the current checker showed when the build was run against it (group A, a-quick-check.tsv).
@{
name='K10-stock-wreck-LuaUI-destruction-notifications-lost'
file='rts\Lua\LuaHandle.cpp'
target='spring'
needsFullMatrix=$true
expectedExit = 1
expectedKinds = @('FeatureDestroyed')
cluster='K10: actual stock-widget visual consequence'
collector='Notification loss alone does not qualify a rendered consequence. Require actual relevant visualPixel differences and an active stock widget; duration claims need refresh/timing records.'
find=@('void CLuaHandle::FeatureDestroyed(const CFeature* feature)
{')
repl=@('void CLuaHandle::FeatureDestroyed(const CFeature* feature)
{
	// ONE FAULT: direct LuaUI destruction delivery is omitted.
	if (name == "LuaUI") return;')
}
