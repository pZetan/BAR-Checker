    @{ name    = 'D6-invert-air-los-mode'
       cluster = 'D6 - hovering and landed aircraft contribute the wrong LOS mode'
       collector = 'S stream los grid per allyteam, plus SYNCRESPONSE n=219 covering the whole run'
       file    = 'rts\Sim\MoveTypes\HoverAirMoveType.cpp'
       # D6 was PARTIAL on a SAMPLING-DENSITY objection - "observed through ~12
       # genState samples, not per frame" - which the P4-5 audit found stale: the NET
       # widening took SYNCRESPONSE from 29 samples covering 13% of the run to 219
       # covering all of it. VERIFIED: '#B NETPERLEG 33 SYNCRESPONSE n=219' is in the
       # baseline net view.
       # DENSITY IS NOT A TEST, so this proves the collector responds to what D6 is
       # about. HoverAirMoveType::SetState sets useAirLos = (newState !=
       # AIRCRAFT_LANDED) - the hovering-vs-landed distinction itself - and
       # LosHandler.cpp:892 reads useAirLos to decide the unit's LOS contribution.
       # Inverting it past f=600 makes hovering aircraft use the landed mode and vice
       # versa, feeding a pure hovering-vs-landed difference into a dense surface.
       find    = '	owner->useAirLos = (newState != AIRCRAFT_LANDED);'
       # RETRY. The first version guarded on gs->frameNum > 600 and MISSED with 1655
       # blocks identical. SetState returns EARLY at line 179 when newState ==
       # aircraftState, so a frame-guarded assignment only fires on a state CHANGE
       # after f=600 - and the harness's aircraft take off early and stay up
       # (UnitEnteredAir 11, UnitLeftAir 1 per run). D6's own trigger is f=435, well
       # before the guard. Guard-free and keyed on the unit id instead, the pattern
       # W21 and D8 already use, so every SetState call is affected whenever it
       # happens - including the takeoffs.
       repl    = '	owner->useAirLos = ((owner->id % 2) == 0) ? (newState == AIRCRAFT_LANDED) : (newState != AIRCRAFT_LANDED);'
       # SIGNATURE RE-AIMED after a DETECTED-UNATTRIBUTED run. The injection was
       # right - the block 'chk_results_ui|#B EV 420' moved - but I pointed the
       # signature at the wrong surface: Count-LosDiff reads the 'los' GRID from the
       # S stream, and the effect landed in the raw sensor EVENTS in the L stream.
       # useAirLos changes how a unit is SEEN, so the crossings it generates move
       # before any grid sample does. Third signature of mine to read the wrong
       # thing while the injection read right.
       sig     = { param($ctl, $run)
                   ((Get-LosEventSeq $ctl) -ne '') -and
                   ((Get-LosEventSeq $ctl) -ne (Get-LosEventSeq $run)) }
       expectedKinds = @('pc', 'u', 'UnitEnteredLos', 'UnitEnteredRadar', 'UnitLeftLos', 'UnitLeftRadar')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'the ORDERED LOS/radar crossing sequence moved - counts are identical, the timing is not' },

