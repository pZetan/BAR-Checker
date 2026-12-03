    @{ name    = 'UTB4-taken-args-drain-time'
       cluster = 'UT-B4 - the taken half of a transfer carries the drain-time team, not the value at delivery'
       collector = 'EV UnitTaken argument list (u d t newteam)'
       file    = 'rts\Sim\Units\Unit.cpp'
       # W19 proves this on UnitGiven. UT-B4 is the SAME event-time-vs-drain-time
       # defect on UnitTaken, and it needs its own injection rather than riding
       # W19's - which is why it sat in the COLLECTOR-DEMONSTRATED band instead of
       # PROVEN. Same anchor as W5-unittaken-delivery-lost, different replacement:
       # W5 removes the delivery, this keeps it and corrupts the arguments. The two
       # are applied in separate runs, so sharing an anchor is fine.
       find    = '	eventHandler.UnitTaken(this, oldteam, newteam);'
       repl    = '	eventHandler.UnitTaken(this, newteam, newteam);'
       sig     = { param($ctl, $run)
                   $a = Get-TakenArgs $ctl
                   $b = Get-TakenArgs $run
                   (($a -ne '') -or ($b -ne '')) -and ($a -ne $b) }
       expectedKinds = @('UnitTaken', 'TeamDied')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'the UnitTaken argument list carries the post-transfer team' },

