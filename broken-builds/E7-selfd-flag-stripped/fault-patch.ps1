    @{ name    = 'E7-selfd-flag-stripped'
       cluster = 'E7 - large explosions / shock fronts; commander detonations'
       collector = 'intended: blast records. MEASURED: 1653 identical - armcom and corcom use the same commanderExplosion for explodeas and selfdestructas, so the selfd flag is a no-op for them'
       file    = 'rts\Lua\LuaSyncedCtrl.cpp'
       find    = @"
	const bool selfDestr = luaL_optboolean(L, 2, false);
"@
       repl    = @"
	const bool selfDestr = luaL_optboolean(L, 2, false) && (gs->frameNum <= 600);
"@
       # Retained as the measurement of flag-explosion equivalence for commanders.
       # VERIFIED 2 Sep 2026 by citation (handoff item 9): armcom.lua:24/48 name
       # explodeas = commanderExplosion and selfdestructas = commanderexplosion, corcom.lua
       # the reverse; UnitDef.cpp:649-650 resolves both through
       # weaponDefHandler->GetWeaponDef, which lower-cases the name (WeaponDefHandler.cpp:48),
       # so both flags select the same def - the equivalence claimed above holds.
       # LIVENESS 2 Sep 2026 (handoff item 9): the f=660 com-blast phase (chk3_oracle.lua:931-949)
       # calls Spring.DestroyUnit(u, true, false), so the patched line (LuaSyncedCtrl.cpp:1971)
       # runs with selfDestr true after f=600 and strips it before ForcedKillUnit (:1985);
       # Unit.cpp:499 then picks deathExpDamages instead of selfdExpDamages. Companion with the
       # same condition one call down: E7-selfd-death-blast-suppressed gates on
       # gs->frameNum > 600 && selfDestruct at Unit.cpp:501 and FAILS (exit 1, 1009 blocks), so
       # selfDestruct does reach KillUnit true after 600 in control. Live fault, no-op by the
       # same-weapon-def citation above.
       expectedExit = 0   # behaviour-preserving change: the wrapper must PASS (sweep sentinel)
       sigName = 'no surface moves; the flag does not select a different explosion for commanders' },
