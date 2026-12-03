    @{ name    = 'D5-crashing-transition-dropped'
       cluster = 'D5 - aircraft shot down: CRASHING transition at a death frame'
       collector = 'intended: u/ulife records of the crash spiral. MEASURED: 1653 blocks identical - the COB CRASHING opcode path is redundant (BAR sets BOTH it and Spring.SetUnitCrashing), so this single-path fault is masked'
       file    = 'rts\Sim\Units\Scripts\UnitScript.cpp'
       find    = @"
					amt->SetState(AAirMoveType::AIRCRAFT_CRASHING);
"@
       repl    = @"
					{ /* D5 broken build: the script-requested CRASHING transition is dropped */ }
"@
       # Retained as the measurement that the COB path alone is maskable. See D5-crashing-state-refused for the proving build.
       # LIVENESS 2 Sep 2026 (handoff item 9, static): the f=520 shootdown deals a lethal hit
       # (chk3_oracle.lua:900-917, AddUnitDamage 100000) to one flying bomber per side; BAR's
       # unit_crashing_aircraft.lua:70-87 (gadget:UnitPreDamaged, crashable def, damage >
       # health, not the com blast) then calls SetUnitCOBValue(COB.CRASHING, 1) at :79 - the
       # path this build drops (UnitScript.cpp:1738) - AND Spring.SetUnitCrashing(true) at :87,
       # which reaches LuaSyncedCtrl.cpp:3391 and sets the state anyway. Live, masked; the
       # convergence build D5-crashing-state-refused (exit 1) proves the transition happens.
       expectedExit = 0   # behaviour-preserving change: the wrapper must PASS (sweep sentinel)
       sigName = 'no surface moves; masked by the Lua SetUnitCrashing path' },
