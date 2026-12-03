    @{ name    = 'A3F114-read-gate-widened'
       cluster = 'A3F114 - the ally read gate is widened so an enemy unit answers a query base returns nil for'
       collector = 'L stream ids record: the pinned id sample keeps GetUnitCurrentCommand for the N lowest ids REGARDLESS OF TEAM, nil included'
       file    = 'rts\Lua\LuaSyncedRead.cpp'
       # The finding stated as a one-token change: GetUnitCurrentCommand gates on
       # ParseAllyUnit, so base returns nil for an enemy unit and the oracle RECORDS that
       # nil. ParseUnit drops the ally gate, the nils become commands, and the pinned id
       # sample is the only place that would show it - which is exactly what it is for.
       find    = 'int LuaSyncedRead::GetUnitCurrentCommand(lua_State* L)
{
	const CUnit* unit = ParseAllyUnit(L, __func__, 1);'
       repl    = 'int LuaSyncedRead::GetUnitCurrentCommand(lua_State* L)
{
	const CUnit* unit = ParseUnit(L, __func__, 1);'
       sig     = { param($ctl, $run)
                   (Count-IdsCmdDiff $ctl $run) -gt 0 }
       expectedKinds = @('ids')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'the pinned id sample cmd column changed for ids base returns nil on' },

