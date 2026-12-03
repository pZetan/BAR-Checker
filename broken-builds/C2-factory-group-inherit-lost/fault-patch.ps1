    @{ name    = 'C2-factory-group-inherit-lost'
       cluster = 'C2 / W21 - factory birth with auto-add-to-selected-group; the inheritance gate silently never fires'
       collector = 'EVNET GroupChanged bucket (order-normalised, content-and-count) vs embedded baseline'
       file    = 'rts\Sim\Units\Unit.cpp'
       # CHECKER-SIDE FIXES CAME FIRST: (1) AutoAddBuiltUnitsToFactoryGroup=1 +
       # AutoAddBuiltUnitsToSelectedGroup=1 in chk3-run.ps1 cfgCommon (engine
       # defaults off - the path was structurally dead; the config alone changed
       # ZERO recorded lines, measured by full ui-stream diff); (2) the churn now
       # groups the armlab each tick (its team-list position sits outside the
       # 0..59 slice rotation - measured: the factory appeared in NO grp line).
       find    = "	if (fromFactory && !selectedUnitsHandler.AutoAddBuiltUnitsToFactoryGroup())`n		return false;"
       repl    = "	if (fromFactory && (!selectedUnitsHandler.AutoAddBuiltUnitsToFactoryGroup() || gs->frameNum > 300))`n		return false;"
       # MEASURED 2 Sep 2026: exit 1, exactly 1 of 1653 blocks differs -
       # #B EVNET 780: 17 lines ctl vs 15 brk, the two missing GroupChanged
       # deliveries (gids 0 and 2) are births inheriting the factory's group.
       # grp lines equalize because the churn re-groups the same newborns
       # identically once their positions enter the slice window; the count is
       # the inheritance's unique trace. (control runs-v3/20260902-091604-check
       # vs broken runs-v3/20260902-091834-quick)
       expectedKinds = @('GroupChanged')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'factory-birth GroupChanged deliveries vanish from the EVNET bucket; single-block count FAIL' },

    # REGRESSION AND FIX (2 Sep 2026, later the same day): the post-D5 sweep
    # showed this build exit-0 - the D5/C7 content reshuffles broke the signal.
    # Root cause measured: Factory.cpp:263 inherits the factory's group ONLY
    # when the buildee ALREADY has one; on the old smaller team-0 list the
    # churn's 0..59 slice happened to group under-construction buildees, and
    # the A5-era larger list pushed them past position 59, so inheritance never
    # fired (the newborn appeared in no grp line; only 2 UnitFromFactory births
    # occur all run - the queues are resource-starved). The churn now groups
    # each lab's current buildee (Spring.GetUnitIsBuilding) every tick, and
    # this build FAILs again: exit 1, '#B EVNET 780' differs, 1 of 1653.

    # CORRECTION 2 Sep 2026 (handoff item 9): 'the queues are resource-starved' above
    # was asserted, not measured, and the record contradicts it - the baseline's t
    # records give team 0 about 100262 metal and 75246 energy at S 600, 100099 and
    # 64673 at S 840 (storage-free, 2000-unit cap). The cause is build time:
    # workertime 150 (armlab.lua:31, corlab.lua:31) is 150/30 = 5 build points per
    # frame (Factory.cpp:84, buildSpeed / GAME_SPEED), and each frame adds
    # amount / buildTime (Unit.cpp:2005): armpw buildtime 1650 (armpw.lua:4) = 330
    # frames per bot, corak 1250 (corak.lua:4) = 250, so the 8-deep queue placed at
    # f=375 (chk3_oracle.lua:747-756) can finish only a few bots before the run ends.
