    @{ name    = 'PROCDEATH-nonzero-exit'
       cluster = 'fault #1 / readme.md process-death - a leg that dies mid-run must FAIL'
       collector = 'PROCESS EXIT CODE (+ the truncated-stream collector behind it)'
       file    = 'rts\Game\Game.cpp'
       # unique by construction: the string literal appears once in the file.
       find    = '	good_fpu_control_registers("CGame::SimFrame");'
       # _Exit, not exit: skips static destructors, so the process cannot hang on the
       # way out and turn a death into a wrapper timeout instead.
       repl    = '	good_fpu_control_registers("CGame::SimFrame");' + [char]10 + '	if (gs->frameNum == 900) std::_Exit(3);'
       sigOut  = { param($out) $out -match 'FAIL-EXIT\(3\)' }
       sigName = 'the wrapper names the exit code: FAIL-EXIT(3)' },

    # ---- the remaining 13 of the 18 --------------------------------------------------
    # Each reproduces the CHAIN its finding describes, not merely 'something differs'.
    # O034 and OC-C4b both reduce UnitDamaged, so neither may use that alone: O034 stops
    # weapons ACQUIRING (so kills fall too), OC-C4b drops only the DELIVERY (damage still
    # lands, so kills do not fall). The pair of counts is what separates them.

