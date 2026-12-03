# imported 24 Sep 2026 from <test-session>\broken-builds (the test session's build; same engine source as engine-src, hashes checked);
# expectedExit / expectedKinds rewritten to what the current checker showed when the build was run against it (group A, a-quick-check.tsv).
@{
name='G01-stock-badge-odd-group-notifications-lost'
file='rts\Game\UI\Groups\GroupHandler.cpp'
target='spring'
needsFullMatrix=$true
expectedExit = 1
expectedKinds = @('GroupChanged')
cluster='G01: actual stock-widget visual consequence'
collector='Notification loss alone does not qualify a rendered consequence. Require actual relevant visualPixel differences and an active stock widget; duration claims need refresh/timing records.'
find=@('			eventHandler.GroupChanged(i);')
repl=@('			if ((i % 2) == 0) eventHandler.GroupChanged(i);')
}
