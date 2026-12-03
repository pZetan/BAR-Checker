# R1-082-setunitrulesparam-errors - failed attempt (6 Sep 2026)

Patch (rts/Lua/LuaSyncedCtrl.cpp, SetUnitRulesParam): after the null check add
`if (gs->frameNum > 600 && (unit->id % 101) == 0) luaL_error(L, "chk probe: rules param refused");`.

Measured twice on content that was later corrected (the unsynced path requests of R1-055 had
perturbed the synced game from S 420; see chk3_oracle_ui.lua's late-window note): runs-v3/
20260906-043130-quick and 20260906-050036-quick vs controls 042117-check and 045534-check -
'[f=0000882] Error: [LuaRules::RunCallInTraceback] error=2 (LUA_ERRRUN) callin=UnitDestroyed
... unit_kill_count.lua:30: chk probe: rules param refused' (unit 22725), '#B DIAGPERLEG 0'
gained the LuaRules error kind, '#B SD 960' lost 'rp 22725 kills=1', exit 1.

Measured on the corrected content: runs-v3/20260906-055758-quick vs control
runs-v3/20260906-055535-check - 'QUICK (incomplete): pass-so-far - 1658 blocks identical',
exit 0. With the synced game back on its unperturbed course no unit whose id is a multiple of
101 receives a SetUnitRulesParam call after f=600 (unit ids are recycled, so which ids exist
late is a property of the game's course); the trigger was content-fragile, not wrong.

Replaced by R1-082-setunitrulesparam-refused-once (the first SetUnitRulesParam call after f=600
is refused, whichever unit it is), a trigger that exists on any content where a gadget sets a
rules param after f=600. No executable is kept here.
