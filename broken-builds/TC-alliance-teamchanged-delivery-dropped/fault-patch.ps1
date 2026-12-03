    @{ name    = 'TC-alliance-teamchanged-delivery-dropped'
       cluster = 'R1-053 ally-relation changes and the TeamChanged delivery - the delivery half (I2 join-team mid-game family)'
       collector = "raw 'TeamChanged 0' line recorded by widget:TeamChanged in the per-leg '#B EVPERLEG all' block of chk_results_ui.txt (content and count, not the landing frame) vs this leg's own embedded baseline"
       file    = 'rts\Net\NetCommands.cpp'
       find    = "					eventHandler.TeamChanged(playerHandler.Player(playerNum)->team);"
       repl    = "					if (gs->frameNum < 0) eventHandler.TeamChanged(playerHandler.Player(playerNum)->team);"
       # NETMSG_ALLIANCE handler (NetCommands.cpp:1389-1430): the relation is still set, units
       # still stop attacking the newly allied allyteam and the console line is still logged,
       # but the TeamChanged callin is never raised (gs->frameNum is never negative in play).
       # CONTENT: the unsynced half of chk3_oracle.lua sends '/ally 2 1' at f=400 with
       # FixedAllies = 0 in the start script (GameSetup.cpp:639); the relation 0<->2 was
       # already set by the synced Spring.SetAlly at f=345 and allyteam 2 (team 2 only) is
       # dead by f=360, so the synced side of the message is a no-op on whatever frame it
       # lands (about 400 frames later at setspeed 20); the widget records the delivery
       # in the per-leg block. Baseline: TeamChanged 1 line per leg on all four legs.
       # MEASURED 4 Sep 2026: wrapper FAIL exit 1; exactly 1 of 1654 blocks differs, '#B EVPERLEG all' in chk_results_ui, kinds TeamChanged only (the 'TeamChanged 0' line is gone); the engine log still carries 'Alliance: you have allied allyteam 2.' so the handler ran and only the callin was dropped; every synced block identical.
       # (control baseline-v3 stored by runs-v3/20260904-215908-baseline (the first baseline attempt, runs-v3/20260904-215513-baseline, delivered TeamChanged on all four legs but its store aborted after h4 without a matching message and was rerun), checked by runs-v3/20260904-220126-check, vs broken runs-v3/20260904-220449-quick)
       expectedKinds = @('TeamChanged')   # record kinds this build must move (sweep signature)
       sigName = 'the alliance message is applied but unsynced Lua is never told: the TeamChanged line vanishes' },
