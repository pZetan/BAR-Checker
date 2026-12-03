    @{ name    = 'W13-suppress-leftradar'
       cluster = 'W13 / sim-misc#6 / F2 / O007 / O037 - UnitLeftRadar the legacy scan produced are missed'
       collector = 'raw LOS-quartet event lines'
       sig     = { param($ctl, $run) (Count-Ev $run 'UnitLeftRadar') -lt (Count-Ev $ctl 'UnitLeftRadar') }
       expectedKinds = @('UnitLeftRadar')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'UnitLeftRadar line count reduced'
       file    = 'rts\Sim\Units\Unit.cpp'
       find    = '				eventHandler.UnitLeftRadar(this, at);'
       repl    = '				if (gs->frameNum <= 600) eventHandler.UnitLeftRadar(this, at);' },

