    @{ name    = 'W5-unittaken-delivery-lost'
       cluster = 'OC-C2 / FW-W5 / UT-A / UT-H / lua-api#6 / lua-journal#10 / UT-C2 / A3F078 / UT-B - a raw delivery goes missing from the event stream'
       collector = 'EV: one raw line per delivery with the full argument list, in delivery order'
       file    = 'rts\Sim\Units\Unit.cpp'
       # W5 is about deliveries that do not arrive, or arrive against a dead subject.
       # Suppressing UnitTaken past f=600 removes exactly one delivery from the stream -
       # the f=840 transfer - and leaves every other event untouched, so a count on that
       # one prefix is the whole signature.
       # FIRST VERSION GUARDED ON gs->frameNum < 600 AND WAS A GUARANTEED NO-OP.
       # Measured after it scored MISSED: the baseline carries SIX UnitTaken lines and
       # ALL SIX sit in '#B EV 180'. Nothing is transferred after f=600, so suppressing
       # deliveries past that point suppressed nothing. Same shape as the decal-expiry
       # null: a guard placed where the event never fires. The frames the collector is
       # exercised at are not a detail to guess - they are in the baseline, and are now
       # read from it.
       find    = '	eventHandler.UnitTaken(this, oldteam, newteam);'
       repl    = '	if (gs->frameNum < 150) eventHandler.UnitTaken(this, oldteam, newteam);'
       sig     = { param($ctl, $run)
                   $a = Count-EvPrefix $ctl 'UnitTaken '
                   $b = Count-EvPrefix $run 'UnitTaken '
                   ($a -ge 0) -and ($b -ge 0) -and ($a -ne $b) }
       expectedKinds = @('UnitTaken', 'TeamDied')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'the UnitTaken delivery count fell - a raw event line is missing' },

