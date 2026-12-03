    @{ name    = 'A3F015-fresh-selection-entry-erased'
       cluster = 'A3F015 / W23 - DrainDestroyed scrubs selection by id alone; a recycled id erases the NEW occupant''s fresh selection entry and the next NETMSG_SELECT omits a unit the player actually has selected'
       collector = 'L-stream selection records (sel/selsorted/selcount, the per-unit IsUnitSelected column at chk3_oracle_ui.lua:248) plus the PERLEG sel-count line, vs embedded baseline'
       file    = 'rts\Game\SelectedUnitsHandler.cpp'
       # CHECKER-SIDE FIX CAME FIRST. The group churn slices Spring.GetTeamUnits(0)
       # and team 0 is team-dead by ~f=910 (com-death after the f=900 kill-selected),
       # so every f>=900 selection fault sat on dead content - this is also why
       # W4-dead-id-survives-the-selection and W4B produced zero L-stream diffs.
       # chk3_oracle.lua's churn now falls back to team 1 when team 0 has no units;
       # re-baselined, control check PASS, then this fault was verified.
       # The fault drops AddUnit's insert for 1-in-3 ids after f>=900, emulating the
       # stale deferred drain erasing the NEW occupant's fresh selection entry.
       # gs resolves in this TU (W4's patch used gs->frameNum here already).
       find    = 'if (selectedUnits.insert(unit->id).second) {'
       repl    = 'if (!(gs->frameNum >= 900 && (unit->id % 3) == 0) && selectedUnits.insert(unit->id).second) {'
       # NO EXECUTABLE PREDICATE BY DESIGN (readme.md: per-case pass/fail predicates
       # are special-case verdict machinery). Detection is the wrapper's blind digest
       # comparison; attribution lives in the row's Broken Build Evidence cell.
       # Measured: first diff #B L 960 - sel 18 ids vs 14, the 4 missing ids all
       # id%3==0, selcount 18 vs 14, 4 u-record selected flags moved / 197 identical,
       # grp 0 moved; streams L=205, PERLEG=193, S/SD/U/UD=0 (sim unmoved); wrapper
       # FAIL exit 1, 398 of 1653 blocks (control runs-v3/20260902-060805-check vs
       # broken runs-v3/20260902-061032-quick).
       expectedKinds = @('sel', 'u', 'selsorted', 'selcount')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'the emitted selection omits fresh id%3==0 entries from f>=900; sel/selcount and the IsUnitSelected column move, the sim does not' },
