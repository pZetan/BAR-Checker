    @{ name    = 'A6-suppress-unitloaded'
       cluster = 'A6 - transport load/unload deliveries are not raised'
       collector = 'EV UnitLoaded (6 records in the baseline) + UnitUnloaded (4)'
       file    = 'rts\Sim\Units\Unit.cpp'
       # A6's trigger is 'transport load/unload + stun + death, f=270-330'; the
       # guard sits before that window so every delivery inside it is suppressed.
       # CONTROL MEASURED BEFORE THE SIGNATURE WAS WRITTEN: 6 UnitLoaded records in
       # the baseline L stream, 4 UnitUnloaded. A six-record collector is precisely
       # the kind that reads as covered and has never been shown to detect anything.
       # The anchor is unique; the sibling UnitUnloaded call is not (two sites), so
       # the load half is the one patched.
       find    = '	eventHandler.UnitLoaded(unit, this);'
       repl    = '	if (!(gs->frameNum > 200)) eventHandler.UnitLoaded(unit, this);'
       sig     = { param($ctl, $run)
                   (Count-Ev $run 'UnitLoaded') -lt (Count-Ev $ctl 'UnitLoaded') }
       expectedKinds = @('UnitLoaded')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'UnitLoaded delivery count fell - the transport load events were suppressed' },

