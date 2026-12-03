    @{ name    = 'UTC1-suppress-taken'
       cluster = 'UT-C1 / B1 (one of the 18, plus the fault-triggers row it localises to at #B EV 180) - UnitTaken dropped for a dead/unresolvable subject'
       collector = 'event stream: MISSING UnitTaken records'
       file    = 'rts\Sim\Units\Unit.cpp'
       find    = '	eventHandler.UnitTaken(this, oldteam, newteam);'
       repl    = '	if (gs->frameNum <= 100) eventHandler.UnitTaken(this, oldteam, newteam);'
       sig     = { param($ctl, $run) (Count-Ev $run 'UnitTaken') -lt (Count-Ev $ctl 'UnitTaken') }
       expectedKinds = @('UnitTaken', 'TeamDied')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'UnitTaken line count reduced' },

