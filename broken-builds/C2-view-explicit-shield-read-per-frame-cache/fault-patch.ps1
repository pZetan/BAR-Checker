# B11 / C2-VIEW (25 Sep 2026): "Omitted weapon versus explicit weapon index in shield reads: the latter can take a
# separate live fallback ... explicit weapon b read retaining a power". The base reads the live weapon on both paths of
# Spring.GetUnitShieldState (LuaSyncedRead.cpp:5002-5023). THIS BUILD serves the explicit-index path from a per-frame
# cache: the first explicit read of a shield in a frame stores its power, every later read in that frame returns the
# stored value - a power set after the first read is not seen until the next frame; the omitted path stays live. The
# checker's 'c2shield' hold (the synced half reads the explicit form once and then drains the shield inside the hold's
# stepped frame; the record reads both forms on the held frame) then shows the explicit read retaining the old power.
@{
name = 'C2-view-explicit-shield-read-per-frame-cache'
file = 'rts\Lua\LuaSyncedRead.cpp'
target = 'spring'
expectedExit = 1
expectedKinds = @('shield')   # MEASURED: to fill (gui2 'shield omitted=... explicit=...' of the c2shield hold)
cluster = 'C2-VIEW: the explicit-index shield read from a per-frame cache - retaining a power the weapon lost'
collector = "gui2's 'c2shield' record ('shield omitted=<enabled>,<power> explicit=<enabled>,<power>')"
find = @('int LuaSyncedRead::GetUnitShieldState(lua_State* L)
{
	const CUnit* unit = ParseInLosUnit(L, __func__, 1);
	if (unit == nullptr)
		return 0;

	const CPlasmaRepulser* shield = nullptr;
	const size_t idx = luaL_optint(L, 2, -1) - LUA_WEAPON_BASE_INDEX;

	if (idx >= unit->weapons.size()) {
		shield = static_cast<const CPlasmaRepulser*>(unit->shieldWeapon);
	} else {
		shield = dynamic_cast<const CPlasmaRepulser*>(unit->weapons[idx]);
	}

	if (shield == nullptr)
		return 0;

	lua_pushnumber(L, shield->IsEnabled());
	lua_pushnumber(L, shield->GetCurPower());
	return 2;
}
')
repl = @('#include <unordered_map>
#include "Sim/Misc/GlobalSynced.h"
// ONE FAULT (B11 / C2-VIEW, 25 Sep 2026): the explicit-index read''s per-frame cache (unit, weapon -> frame, power)
static std::unordered_map<long long, std::pair<int, float>> n11ShieldCache;
int LuaSyncedRead::GetUnitShieldState(lua_State* L)
{
	const CUnit* unit = ParseInLosUnit(L, __func__, 1);
	if (unit == nullptr)
		return 0;

	const CPlasmaRepulser* shield = nullptr;
	const size_t idx = luaL_optint(L, 2, -1) - LUA_WEAPON_BASE_INDEX;
	const bool explicitIdx = (idx < unit->weapons.size());

	if (!explicitIdx) {
		shield = static_cast<const CPlasmaRepulser*>(unit->shieldWeapon);
	} else {
		shield = dynamic_cast<const CPlasmaRepulser*>(unit->weapons[idx]);
	}

	if (shield == nullptr)
		return 0;

	lua_pushnumber(L, shield->IsEnabled());
	if (explicitIdx) {
		// ONE FAULT (B11 / C2-VIEW): the first explicit read of the frame stores the power, later reads return it
		auto& c = n11ShieldCache[((long long)unit->id << 8) + (long long)idx];
		if (c.first != gs->frameNum)
			c = std::make_pair(gs->frameNum, shield->GetCurPower());
		lua_pushnumber(L, c.second);
	} else {
		lua_pushnumber(L, shield->GetCurPower());
	}
	return 2;
}
')
}
