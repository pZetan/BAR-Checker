    @{ name    = 'W1-stale-waypoint'
       cluster = 'FW-W1 / O018 / A3F103 / D3 - pathing waypoint state reported stale to a caller (the cluster also holds three QTPFS rows whose ids contain spaces, so the gate parser cannot name them and they are deliberately not claimed)'
       collector = 'S/U mt records - the currwaypoint/nextwaypoint columns added by P3-4'
       file    = 'rts\Lua\LuaSyncedRead.cpp'
       # Read-side, like W23: the finding is about the waypoint a caller SEES, and a
       # read-side offset reproduces that without perturbing the pathfinder itself
       # (which would move every unit and detect via a 6,000-line synced difference,
       # proving the run diverged rather than that this collector saw anything).
       find    = '		HSTR_PUSH_NUMBER(L, "currwaypointx", (groundmt->GetCurrWayPoint()).x);'
       repl    = '		HSTR_PUSH_NUMBER(L, "currwaypointx", (groundmt->GetCurrWayPoint()).x + ((gs->frameNum > 600) ? 1.0f : 0.0f));'
       sig     = { param($ctl, $run) (Count-WaypointDiff $ctl $run) -gt 0 }
       expectedKinds = @('mt')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'the mt waypoint columns moved for the same unit id' },

