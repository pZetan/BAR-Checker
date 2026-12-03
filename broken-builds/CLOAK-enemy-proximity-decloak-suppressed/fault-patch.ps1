    @{ name    = 'CLOAK-enemy-proximity-decloak-suppressed'
       cluster = 'census housekeeping 4 Sep 2026 - cloak/decloak transition deliveries (EV UnitDecloaked)'
       collector = "raw UnitDecloaked / UnitCloaked lines in the #B EV blocks of the L view (chk3_oracle_ui.lua) vs embedded baseline; the team energy ledger (t record) moves as collateral through the cloak upkeep"
       file    = 'rts\Sim\Units\Unit.cpp'
       find    = "		closestEnemy = CGameHelper::GetClosestEnemyUnitNoLosTest(this, midPos, decloakDistance, allyteam, unitDef->decloakSpherical, modInfo.decloakRequiresLineOfSight);"
       repl    = "		closestEnemy = (gs->frameNum > 600) ? nullptr : CGameHelper::GetClosestEnemyUnitNoLosTest(this, midPos, decloakDistance, allyteam, unitDef->decloakSpherical, modInfo.decloakRequiresLineOfSight);"
       # CUnit::GetNewCloakState (Unit.cpp:2503-2521): past f=600 the enemy-proximity search
       # is skipped, so SlowUpdateCloak (:2524-2534) never decloaks a cloaked unit.
       # CONTENT: the f=612 'decloak' phase (chk3_oracle.lua:1017) places a side-2 bot 30
       # elmos from each cloaked commander (armcom.lua:37 mincloakdistance = 50; LOS not
       # required, ModInfo.cpp:123); the engine decloaks it before the f=660 com-blast.
       # Baseline: UnitDecloaked 1 line and UnitCloaked 2 lines per leg, all four legs.
       # MEASURED 4 Sep 2026: exit 1; '#B EV 660' loses its UnitDecloaked line and the
       # re-cloak's UnitCloaked line; 420 S/U blocks from S 660 on differ only in the t
       # record (team energy: the commander keeps paying cloakcost 100, armcom.lua:15,
       # until the blast); u 6695 unchanged at S 660; all ph lines ok. (control baseline-v3
       # of runs-v3/20260904-193449-check vs broken runs-v3/20260904-200651-quick)
       expectedKinds = @('UnitDecloaked', 'UnitCloaked', 't')   # record kinds this build must move (sweep signature)
       sigName = 'the cloaked commander never decloaks: the EV transition lines vanish and the energy ledger drifts' },
