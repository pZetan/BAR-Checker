    @{ name    = 'W2-double-gamepaused'
       cluster = 'events-threading#0 / O068 / A3F105 / O048 / FW-W2 / TEAMDIED-1-gamepaused-same-defect - a net-delivered event handled twice'
       collector = 'EVPERLEG: the GamePaused record count (2 in the baseline)'
       file    = 'rts\Net\NetCommands.cpp'
       # The cluster's collector is 'raw GamePaused / AddConsoleLine / TeamDied /
       # LOS-quartet event lines - a double delivery'. Two confirmed cases already
       # perturb that collector from other directions (W2-double-teamdied doubles
       # TeamDied, O058K1 doubles the console line); this takes the third named
       # member, and TEAMDIED-1-gamepaused-same-defect is literally about this event.
       # GamePaused lives in the PER-LEG block because the pause lands on a net-timed
       # frame, so it is compared against each leg's own baseline - which detects a
       # changed COUNT perfectly well, since the count is not what varies by leg.
       find    = '				eventHandler.GamePaused(playerNum, gs->paused);'
       repl    = '				eventHandler.GamePaused(playerNum, gs->paused); eventHandler.GamePaused(playerNum, gs->paused);'
       sig     = { param($ctl, $run)
                   (Count-Ev $run 'GamePaused') -gt (Count-Ev $ctl 'GamePaused') }
       expectedKinds = @('GamePaused')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'the GamePaused record count rose - the event was handled twice' },

