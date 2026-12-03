    @{ name    = 'W2-double-teamdied'
       cluster = 'W2 / TEAMDIED-2b / I2 - a parked whole-event record re-invoked at drain'
       collector = 'event stream COUNT (two lines where base has one)'
       sig     = { param($ctl, $run) (Count-Ev $run 'TeamDied') -eq 2 * (Count-Ev $ctl 'TeamDied') }
       expectedKinds = @('TeamDied')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'TeamDied line count exactly doubled'
       file    = 'rts\Sim\Misc\Team.cpp'
       find    = '	eventHandler.TeamDied(teamNum);'
       repl    = '	eventHandler.TeamDied(teamNum); eventHandler.TeamDied(teamNum);' },

