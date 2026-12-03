    @{ name    = 'D5-luacrashing-dropped'
       cluster = 'D5 - aircraft shot down: CRASHING transition at a death frame'
       collector = 'intended: u/ulife records of the crash spiral. MEASURED: 1653 blocks identical - masked by the COB opcode path (BAR sets both), and at the time no aircraft entered CRASHING in content at all'
       file    = 'rts\Lua\LuaSyncedCtrl.cpp'
       find    = @"
		if ( wantCrash && (aircraftState != AAirMoveType::AIRCRAFT_LANDED))
			amt->SetState(AAirMoveType::AIRCRAFT_CRASHING);
"@
       repl    = @"
		if ( wantCrash && (aircraftState != AAirMoveType::AIRCRAFT_LANDED) && gs->frameNum <= 100)
			amt->SetState(AAirMoveType::AIRCRAFT_CRASHING);
"@
       # Retained as the measurement that the Lua path alone is maskable.
       # LIVENESS 2 Sep 2026 (handoff item 9, static): the f=520 shootdown deals a lethal hit
       # (chk3_oracle.lua:900-917) to one flying bomber per side; BAR's
       # unit_crashing_aircraft.lua:87 (gadget:UnitPreDamaged) calls Spring.SetUnitCrashing(true)
       # at f=520 > 100, so the guarded line (LuaSyncedCtrl.cpp:3391) is reached and refused;
       # the same handler's :79 SetUnitCOBValue(COB.CRASHING, 1) reaches UnitScript.cpp:1738 and
       # sets the state anyway. Live, masked; D5-crashing-state-refused (exit 1) proves the
       # transition happens.
       expectedExit = 0   # behaviour-preserving change: the wrapper must PASS (sweep sentinel)
       sigName = 'no surface moves; masked by the COB opcode path' },
