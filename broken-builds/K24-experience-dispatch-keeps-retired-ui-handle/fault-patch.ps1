# imported 24 Sep 2026 from <test-session>\broken-builds (the test session's build; same engine source as engine-src, hashes checked);
# expectedExit / expectedKinds rewritten to what the current checker showed when the build was run against it (group A, a-quick-check.tsv).
@{
name = 'K24-experience-dispatch-keeps-retired-ui-handle'
file = 'rts\System\EventHandler.cpp'
target = 'headless'
expectedKinds = @()
expectedExit = 1
cluster = 'K24'
collector = 'Exit/stream/error outcomes; retain matching symbols and establish the intended lifetime/context failure from raw engine output. Unrelated failures do not qualify.'
find = @('void CEventHandler::RemoveClient(CEventClient* ec)
{
	if (mouseOwner == ec)
		mouseOwner = nullptr;

	ListRemove(handles, ec);

	for (const auto& element: eventMap) {
		const EventInfo& ei = element.second;

		if (!ei.HasPropBit(MANAGED_BIT))
			continue;

		RemoveEvent(ec, element.first);
	}
}')
repl = @('void CEventHandler::RemoveClient(CEventClient* ec)
{
	if (mouseOwner == ec)
		mouseOwner = nullptr;

	ListRemove(handles, ec);

	for (const auto& element: eventMap) {
		const EventInfo& ei = element.second;

		if (!ei.HasPropBit(MANAGED_BIT))
			continue;

		// ONE FAULT: retain one dispatch subscription to the retired UI handle.
		if (ec->GetName() == "LuaUI" && element.first == "UnitExperience") continue;
		RemoveEvent(ec, element.first);
	}
}')
}
