    @{ name    = 'W13-los-grid-allyteam-skipped'
       cluster = 'FW-W13 / A3F061 - the per-allyteam LOS/radar grid stops being updated for one allyteam'
       collector = 'S stream los record: the LOS/radar/air-los grid sampled per allyteam on a fixed grid'
       file    = 'rts\Sim\Units\UnitHandler.cpp'
       # W13 is about the per-allyteam sensor grids, so the injection stops maintaining
       # ONE of them (allyteam 1) after f=600 and leaves the others alone. The grid for
       # that allyteam then freezes while the units it is tracking keep moving.
       find    = '			unit->UpdateLosStatus(at);'
       repl    = '			if (!(gs->frameNum > 600 && at == 1)) unit->UpdateLosStatus(at);'
       # THE SIGNATURE READ THE WRONG HALF OF ITS OWN COLLECTOR. Scored
       # DETECTED-UNATTRIBUTED: the check failed on '#B EV 960' but the los GRID rows did
       # not move, because that grid is sampled through a position-based API and not from
       # per-unit losStatus. The RAW LOS EVENT LINES did move - and W13's collector names
       # those too ("raw UnitEnteredLos/LeftLos/EnteredRadar/LeftRadar lines"). Both
       # halves are now read, which is what the collector always said.
       sig     = { param($ctl, $run)
                   ((Count-LosDiff $ctl $run) -gt 0) -or
                   ((Count-LosEventDiff $ctl $run) -gt 0) }
       expectedKinds = @('UnitEnteredLos', 'UnitEnteredRadar')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'the per-allyteam LOS grid or its raw LOS event lines diverged' },

    # WITHDRAWN, not fixed - 'SYNCED-bridge-returns-stale-number' (O043/O049/A3F074).
    # It scored MISSED and the post-mortem killed the design rather than the threshold:
    #   - the static counter fired at >20000 bridge calls; the oracle makes roughly ONE
    #     per checkpoint, so ~56 in a whole run. The guard was never reached.
    #   - and it would not have worked at any threshold. SyncTableIndex returns the
    #     chkora TABLE; the numbers the oracle records are read off the COPY afterwards,
    #     so lua_isnumber on the bridge return is false every time.
    # The faithful injection is a CACHE - hold the first copied value and return it
    # forever - but SyncTableIndex serves every SYNCED lookup in the game, and BAR's own
    # gadgets read SYNCED constantly, so caching all of them would destabilise the run
    # rather than produce a recorded difference. A case that breaks the run is not a
    # test of a collector. Left unproven and honest rather than shipped half-understood.

