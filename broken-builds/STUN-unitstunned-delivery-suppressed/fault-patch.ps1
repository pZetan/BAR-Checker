    @{ name    = 'STUN-unitstunned-delivery-suppressed'
       cluster = 'CODE-ENUMERATED row 718 - stun/paralyze transition deliveries (EV UnitStunned)'
       collector = 'raw UnitStunned lines in the #B EV blocks of the L view (chk3_oracle_ui.lua:112) vs embedded baseline'
       file    = 'rts\Sim\Units\Unit.cpp'
       find    = "	eventHandler.UnitStunned(this, stun);"
       repl    = "	if (gs->frameNum <= 600) eventHandler.UnitStunned(this, stun);"
       # CUnit::SetStunned's single dispatch (Unit.cpp:959): past f=600 the transition is
       # applied but never delivered. Baseline (cycle-2 land-move content): 9 UnitStunned
       # deliveries in EV 0/120/300/360/1020, identical on all four legs.
       # MEASURED 3 Sep 2026: exit 1, exactly 1 of 1653 blocks differs - '#B EV 1020'
       # loses its two UnitStunned lines (9 ctl vs 7 brk over the run); every S/U/L block
       # identical (the stun state itself is unchanged, only the delivery is missing);
       # all ph lines ok. (control baseline-v3 of runs-v3/20260903-000222-check vs broken
       # runs-v3/20260903-004205-quick)
       expectedKinds = @('UnitStunned')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'late UnitStunned deliveries vanish from EV while the recorded stun state stays' },
