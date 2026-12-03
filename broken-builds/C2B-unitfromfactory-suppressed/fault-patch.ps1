    @{ name    = 'C2B-unitfromfactory-suppressed'
       cluster = 'C2 fix-history row - UnitFromFactory armed by the clear-position factory content; delivery suppressed'
       collector = 'EV stream raw UnitFromFactory deliveries vs embedded baseline'
       file    = 'rts\Sim\Units\UnitTypes\Factory.cpp'
       find    = "	eventHandler.UnitFromFactory(buildee, this, !buildeeIdle);"
       repl    = "	if (gs->frameNum <= 300) eventHandler.UnitFromFactory(buildee, this, !buildeeIdle);"
       # MEASURED 2 Sep 2026: exit 1, 2 of 1653 blocks differ - the two EV blocks
       # holding the run's UnitFromFactory deliveries (first #B EV 780, 1 line
       # ctl vs 0 brk; whole-run 2 vs 0). Proves the armed trigger is live and
       # its suppression is caught. (control runs-v3/20260902-091604-check vs
       # broken runs-v3/20260902-094647-quick)
       expectedKinds = @('UnitFromFactory')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'UnitFromFactory deliveries vanish from the EV stream' },
