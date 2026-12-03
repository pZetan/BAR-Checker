    @{ name    = 'OCW2a-suppress-create'
       cluster = 'OC-W2a / A2 / C2 (one of the 18, plus two fault-triggers rows whose collector this proves) - never-existed suppression drops UnitCreated'
       collector = 'event stream: MISSING creation records'
       file    = 'rts\Sim\Units\Unit.cpp'
       find    = '	eventHandler.UnitCreated(this, builder);'
       repl    = '	if (!(gs->frameNum > 100 && (id % 2) == 0)) eventHandler.UnitCreated(this, builder);'
       sig     = { param($ctl, $run) (Count-Ev $run 'UnitCreated') -lt (Count-Ev $ctl 'UnitCreated') }
       sigName = 'UnitCreated line count reduced' },

