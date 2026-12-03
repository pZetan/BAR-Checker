# Unit 8 idea 5 (the operator's ruling 46, 1 Oct 2026; the Unit 8 review, the research report's "A concrete nested damage
# dependency"): BAR's unit_area_timed_damage.lua sets GG.InTimedDamageArea[1] around its Spring.AddUnitDamage call and
# clears it after; unit_shield_behaviour.lua reads that slot inside UnitPreDamaged - raised by CUnit::DoDamage
# (Unit.cpp:1340) within the AddUnitDamage call - to block a repeating area's damage for units covered by a shield that
# blocked the area's first explosion (isAreaBlocked: currentArea[1].suppressed). THIS BUILD takes the path a parallel
# damage phase would take with its Lua callins moved to the commit point: a UnitPreDamaged raised from Spring.AddUnitDamage
# is queued (the ids and the damage captured) and run at the start of the next frame's unit update, its answer discarded;
# the damage is applied at once with the unmodified value. The shield gadget then reads the slot after the caller
# cleared it (a nil index, a logged Lua error) and never blocks the area's damage: the checker's covered bots take the
# tick they should not. The scene 'area-shield' (chk3_oracle.lua, 4797-4800; the operator's ruling 52): eight Gaia bots
# under a Gaia armgate and one 700 elmos away; at 4800, before the read, the oracle runs unit_area_timed_damage.lua's own
# steps (this game loads no area weapon, so that gadget removes itself): the area weapon registered in GG.EnvAreaWeapons as
# getExplosionParams does, each area's shield list taken through GG.Shields.GetCoveringShieldUnits as addTimedExplosion
# does, and one tick issued as damageTargetsInAreas does - GG.InTimedDamageArea[1] set around Spring.AddUnitDamage and
# cleared after it. On the base the eight covered bots keep their health and the lone one loses 30; on this build all
# nine lose 30 ('areashield' line of the S block of 4800; the bots' 'u' lines carry the healths too). Damage from projectiles and explosions raised by the engine itself, and Lua damage of the engine's own types or a real
# weapon's, is as before - 2 Oct 2026: the first form deferred every Lua-raised damage's callin and moved the whole game from
# frame 540 (runs-v3/20261002-100313-quick: 392 blocks, BAR's own gadgets raise Lua damage throughout), so its proof was not
# the idea's record; narrowed to the game-defined types, which only the area scene raises.
@{
name = 'U8-lua-damage-callin-deferred-a-frame'
target = 'headless'
expectedExit = 1
expectedKinds = @('areashield', 'u')   # MEASURED 2 Oct 2026: (filled from the proof run)
cluster = 'Unit 8 idea 5: the UnitPreDamaged of a Lua-raised damage of a game-defined type (an area weapon''s) run at the next frame''s commit, the damage applied unmodified'
collector = "the S block's 'areashield <enabled> <power> <weapon> <healths>' line at 4800 and the bots' 'u' lines (chk3_oracle.lua, the scene of 4797 and its tick at 4800)"
requiredLeg = 'h1'
changes = @(
  @{ file = 'rts\Lua\LuaSyncedCtrl.cpp';
     find = @('	unit->DoDamage(damages, impulse, attacker, weaponDefID, -1);
	return 0;
}
');
     repl = @('	{
		// (Unit 8 idea 5 build, 1-2 Oct 2026: a damage raised from Lua with a game-defined damage type - an id below the
		// engine''s own KilledByLua, as BAR''s area weapons register theirs - defers its UnitPreDamaged; CUnit::DoDamage reads this)
		extern bool chkInLuaAddUnitDamage;
		chkInLuaAddUnitDamage = (weaponDefID < -CSolidObject::DAMAGE_KILLED_LUA);
		unit->DoDamage(damages, impulse, attacker, weaponDefID, -1);
		chkInLuaAddUnitDamage = false;
	}
	return 0;
}
') },
  @{ file = 'rts\Sim\Units\Unit.cpp';
     find = @('	if (eventHandler.UnitPreDamaged(this, attacker, baseDamage, weaponDefID, projectileID, isParalyzer, &baseDamage, &impulseMult))
		return;

	script->WorldHitByWeapon(-(impulse * impulseMult).SafeNormalize2D(), weaponDefID, /*inout*/ baseDamage);
');
     repl = @('	// ONE FAULT (Unit 8 idea 5, the operator''s rulings 46 and 52, 1-2 Oct 2026): a damage raised from Spring.AddUnitDamage
	// with a game-defined damage type (below the engine''s KilledByLua: BAR''s area weapons) has its UnitPreDamaged queued and run at the next frame''s commit (CUnitHandler::Update), its answer discarded; the damage is
	// applied now, unmodified. The engine''s own damage (projectiles, explosions) keeps the callin in place.
	extern bool chkInLuaAddUnitDamage;
	extern void ChkQueueDeferredPreDamage(int unitID, int attackerID, float damage, int weaponDefID, int projectileID, bool paralyzer);
	if (chkInLuaAddUnitDamage) {
		ChkQueueDeferredPreDamage(id, (attacker != nullptr)? attacker->id: -1, baseDamage, weaponDefID, projectileID, isParalyzer);
	} else
	if (eventHandler.UnitPreDamaged(this, attacker, baseDamage, weaponDefID, projectileID, isParalyzer, &baseDamage, &impulseMult))
		return;

	script->WorldHitByWeapon(-(impulse * impulseMult).SafeNormalize2D(), weaponDefID, /*inout*/ baseDamage);
') },
  @{ file = 'rts\Sim\Units\UnitHandler.cpp';
     find = @('void CUnitHandler::Update()
{
	inUpdateCall = true;

	DeleteUnits();
');
     repl = @('// (Unit 8 idea 5 build, 1 Oct 2026: the UnitPreDamaged callins a Lua-raised damage deferred, run at the next frame''s
// commit with their answers discarded; see Unit.cpp DoDamage)
bool chkInLuaAddUnitDamage = false;
struct ChkDeferredPreDamage { int unitID; int attackerID; float damage; int weaponDefID; int projectileID; bool paralyzer; };
static std::vector<ChkDeferredPreDamage> chkDeferredPreDamage;
void ChkQueueDeferredPreDamage(int unitID, int attackerID, float damage, int weaponDefID, int projectileID, bool paralyzer)
{
	chkDeferredPreDamage.push_back({unitID, attackerID, damage, weaponDefID, projectileID, paralyzer});
}
void CUnitHandler::Update()
{
	inUpdateCall = true;

	if (!chkDeferredPreDamage.empty()) {
		std::vector<ChkDeferredPreDamage> queued;
		queued.swap(chkDeferredPreDamage);
		for (const ChkDeferredPreDamage& d: queued) {
			const CUnit* u = GetUnit(d.unitID);
			if (u == nullptr || u->isDead)
				continue;
			const CUnit* a = (d.attackerID >= 0)? GetUnit(d.attackerID): nullptr;
			float newDamage = d.damage, impulseMult = 1.0f;
			eventHandler.UnitPreDamaged(u, a, d.damage, d.weaponDefID, d.projectileID, d.paralyzer, &newDamage, &impulseMult);
		}
	}

	DeleteUnits();
') }
)
}
