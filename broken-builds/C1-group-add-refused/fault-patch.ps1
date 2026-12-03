    @{ name    = 'C1-group-add-refused'
       cluster = 'C1 / W21 - group churn + group hotkeys; the group container silently refuses members'
       collector = 'L-stream grp records (and downstream sel via the group hotkey), EVNET GroupChanged count, PERLEG sel count'
       file    = 'rts\Game\UI\Groups\Group.cpp'
       # GUARD-FREE by necessity: gs does not resolve in Group.cpp (a frame-guarded
       # variant failed to compile; the TU includes GlobalUnsynced.h which has no
       # frame counter). Content-scoped anyway: the churn at chk3_oracle.lua:1145
       # is the run's group-mutation content from f=120 on.
       find    = "	if (unit->team != ghIndex || unit->noGroup)`n		return false;"
       repl    = "	if (unit->team != ghIndex || unit->noGroup || ((unit->id % 3) == 0))`n		return false;"
       # MEASURED 2 Sep 2026: exit 1, 29 of 1653 blocks differ, first #B L 120.
       # grp 0: 12 members ctl vs 9 brk, missing ids 4206/14334/16146 all id%3==0;
       # sel diverges downstream because SendCommands('group N') re-selects from
       # the thinned container; streams L=15 EVNET=2 PERLEG=12. Second proving
       # build beside A3F015-fresh-selection-entry-erased for the C1 row.
       # (control runs-v3/20260902-085248-check vs broken
       # runs-v3/20260902-085929-quick)
       expectedKinds = @('sel', 'u', 'grp', 'selsorted', 'selcount', 'GroupChanged')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'grp records lose id%3==0 members from the first churn tick; group-hotkey selection thins with them' },
