    @{ name    = 'luajournal2-skip-give-for-dead'
       cluster = 'lua-journal#2 (of the 18) - give records skipped at drain (base has no parking, so the SUBJECT-DIED condition is not reproducible; the collector under test is records lost from the give stream)'
       collector = 'event stream: MISSING UnitGiven records'
       file    = 'rts\Sim\Units\Unit.cpp'
       find    = '	eventHandler.UnitGiven(this, oldteam, newteam);'
       # isDead is false at this point - Unit.cpp:1585 raises UnitGiven mid-transfer while
       # the subject is alive - so the first guard never fired and the run PASSED. The
       # collector under test is 'records lost from the give stream', which this does.
       repl    = '	if (!(gs->frameNum > 100 && (id % 2) == 0)) eventHandler.UnitGiven(this, oldteam, newteam);'
       sig     = { param($ctl, $run) (Count-Ev $run 'UnitGiven') -lt (Count-Ev $ctl 'UnitGiven') }
       expectedKinds = @('TeamDied', 'UnitGiven', 'SYNCRESPONSE')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'UnitGiven records lost from the give stream (half the subjects)' },

