# Review row 62 (30 Sep 2026; the operator's answer 17 of the same day): the stock selection graphic cleared at
# deselection. Attack Range GL4 pops its ring when Spring.GetSelectedUnits no longer holds the unit (the widget handler
# polls it at every CommandsChanged, barwidgets.lua:2288, and the widget re-reads it every third frame); the base answers
# the live set (LuaUnsyncedRead.cpp GetSelectedUnits: selectedUnitsHandler.selectedUnits). THIS BUILD, past frame 400,
# answers an EMPTY selection with the last non-empty one - a cached answer a clear never refreshes - so the presentation
# is never told the selection went: the gui2 c2select2 hold (522; the selection cleared at 500) still shows the ring at A
# where the base shows none. Gate 400: the churn (121-290 on gui2) and the heavy-max selection (56-93) stay as they are.
@{
name = 'empty-selection-read-answers-the-last-selection'
file = 'rts\Lua\LuaUnsyncedRead.cpp'
target = 'spring'
expectedExit = 1
expectedKinds = @('ring')   # MEASURED 30 Sep 2026, runs-v3/20260930-225508-check: gui2 cap 'ring c2select2 at A' (base none); beside it the held 'sel' reads stay 1 and gui2's 'SelectionChanged n=0' line is gone, the gui leg's L 'sel'/'selids' move
cluster = 'review row 62: the stock selection graphic kept after deselection'
collector = "the gui2 c2select2 capture's 'ring' line (none on the base)"
find = @('int LuaUnsyncedRead::GetSelectedUnits(lua_State* L)
{
	PushNumberContainerAsArray(L, selectedUnitsHandler.selectedUnits);
	return 1;
}
')
repl = @('int LuaUnsyncedRead::GetSelectedUnits(lua_State* L)
{
	// ONE FAULT (review row 62, 30 Sep 2026): past frame 400 an EMPTY selection is answered with the last non-empty one -
	// a cached answer that a clear never refreshes - so the stock selection graphics are never told the selection went
	static std::vector<int> chkLastSelection;
	if (gs->frameNum > 400) {
		if (!selectedUnitsHandler.selectedUnits.empty())
			chkLastSelection.assign(selectedUnitsHandler.selectedUnits.begin(), selectedUnitsHandler.selectedUnits.end());
		if (selectedUnitsHandler.selectedUnits.empty() && !chkLastSelection.empty()) {
			PushNumberContainerAsArray(L, chkLastSelection);
			return 1;
		}
	}
	PushNumberContainerAsArray(L, selectedUnitsHandler.selectedUnits);
	return 1;
}
')
}
