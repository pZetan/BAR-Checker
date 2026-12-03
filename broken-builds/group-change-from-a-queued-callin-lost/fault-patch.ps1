# Review row 23 (30 Sep 2026): a group change issued from INSIDE a queued callin. The base applies Spring.SetUnitGroup
# wherever it is called - inside a UnitFinished delivery included (LuaUnsyncedCtrl::SetUnitGroup -> CUnit::SetGroup; the
# widget then gets one GroupChanged per group per main-loop iteration, GroupHandler.cpp:284-287). THIS BUILD drops the
# change when it is made from inside the UnitFinished callin - a port that queues that callin and applies a group change
# made from it against a handler it no longer holds. The checker's scene: gui2's unsynced gadget puts every team-1 unit
# finished on the transport strip inside the churn windows (121-170, 241-290) into group 5 from gadget:UnitFinished
# (chk3_oracle.lua); the widget's 'GroupChanged 5' deliveries and the 'grp' lines of gui2 carry it.
@{
name = 'group-change-from-a-queued-callin-lost'
target = 'spring'
expectedExit = 1
expectedKinds = @('GroupChanged')   # MEASURED 30 Sep 2026, runs-v3/20260930-180342-check: gui2 'FAIL - block chk_results_ui|#B EVNET 240' GroupChanged=41 grp=2 (the 'GroupChanged 5' deliveries 50 -> 9; the grp 5 line without the units finished on the strip); no other leg moved
cluster = 'Group changes issued from inside a queued callin: the change made inside a UnitFinished delivery is lost'
collector = "gui2's 'GroupChanged 5' deliveries (the EVNET blocks 240 and 360) and its 'grp' lines"
changes = @(
  @{ file = 'rts\Lua\LuaHandle.cpp';
     find = @('void CLuaHandle::UnitFinished(const CUnit* unit)
{
	static const LuaHashString cmdStr(__func__);
	UnitCallIn(cmdStr, unit);
}
');
     repl = @('bool chkInsideUnitFinished = false;   // ONE FAULT (review row 23, 30 Sep 2026): the delivery flagged for SetUnitGroup
void CLuaHandle::UnitFinished(const CUnit* unit)
{
	static const LuaHashString cmdStr(__func__);
	chkInsideUnitFinished = true;
	UnitCallIn(cmdStr, unit);
	chkInsideUnitFinished = false;
}
') },
  @{ file = 'rts\Lua\LuaUnsyncedCtrl.cpp';
     find = @('int LuaUnsyncedCtrl::SetUnitGroup(lua_State* L)
{
	if (gs->noHelperAIs)
		return 0;
');
     repl = @('extern bool chkInsideUnitFinished;
int LuaUnsyncedCtrl::SetUnitGroup(lua_State* L)
{
	if (gs->noHelperAIs)
		return 0;
	// ONE FAULT (review row 23, 30 Sep 2026): a group change made from inside the UnitFinished callin is dropped
	if (chkInsideUnitFinished)
		return 0;
') }
)
}
