# B14 / N03 (25 Sep 2026): "Cloak-dependent DefaultCommand uses stale optional GetUnitStates field" (handover N03:
# "one stale optional fifth return from GetUnitStates(id,false,true). Saved MOVE10 -> ATTACK20"). The stock widget
# unit_default_spy_move_cloaked.lua reads the fifth return of the optional (non-table) form for the selected units that
# can build, cloak and move, and its DefaultCommand callin turns the GUI's default into MOVE while one is cloaked. The
# base returns unit->wantCloak live in both forms (LuaSyncedRead.cpp GetUnitStates). THIS BUILD makes the optional
# form's fifth return the value of the unit's FIRST optional read (a per-unit copy taken then, never refreshed): a
# unit read before its cloak is reported uncloaked ever after through that form; the table form is untouched. The
# checker's scene reads the default command over a feature with a cloakable team-0 decoy selected, before and after
# its cloak (fresh selections): the base shows RECLAIM then MOVE; this build shows RECLAIM twice.
@{
name = 'B14-unit-states-optional-form-cloak-field-stale'
file = 'rts\Lua\LuaSyncedRead.cpp'
target = 'spring'
expectedExit = 1
expectedKinds = @('n03')   # MEASURED 1 Oct 2026, runs-v3/20261001-003133-check: gui3 '#B GUIPERLEG n03' - 'n03 cloaked hit unit:19960 default 20:Attack cloak=false' (base 10:Move cloak=true, the stock spy-move widget's rule) and 'n03 decloaked ... default 10:Move cloak=true' (base 20:Attack cloak=false): the optional-form cloak field from the first read of each unit
cluster = 'B14 / N03: the optional form of GetUnitStates reports a stale cloak field, so the stock widget keeps the default command at RECLAIM on a cloaked builder'
collector = "the gui leg's 'n03 after' line (the default command over a feature with the cloaked decoy selected)"
find = @('int LuaSyncedRead::GetUnitStates(lua_State* L)
{
',
'		if (binState) {
			lua_pushboolean(L, unit->commandAI->repeatOrders);
			lua_pushboolean(L, unit->wantCloak);
')
repl = @('#include <unordered_map>
// ONE FAULT (B14 / N03, 25 Sep 2026): the optional form of GetUnitStates keeps each unit''s cloak field from its first read
static std::unordered_map<int, bool> chkFirstReadWantCloak;
int LuaSyncedRead::GetUnitStates(lua_State* L)
{
',
'		if (binState) {
			lua_pushboolean(L, unit->commandAI->repeatOrders);
			if (chkFirstReadWantCloak.find(unit->id) == chkFirstReadWantCloak.end())
				chkFirstReadWantCloak[unit->id] = unit->wantCloak;
			lua_pushboolean(L, chkFirstReadWantCloak[unit->id]);
')
}
