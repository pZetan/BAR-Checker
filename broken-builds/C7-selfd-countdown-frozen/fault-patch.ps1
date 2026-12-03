    @{ name    = 'C7-selfd-countdown-frozen'
       cluster = 'C7 - self-destruct en masse; armed countdowns never expire'
       collector = 'S/U/L unit liveness records and EV deliveries around the expiry checkpoint'
       file    = 'rts\Sim\Units\Unit.cpp'
       # CHECKER-SIDE FIXES CAME FIRST (measured at each step): the roster
       # vehicles never survive to expiry - this build ran 1653 blocks identical
       # against the f=1140 placement (detonation ~1290 > the f=1250 endgame
       # kill) AND an f=1020 placement (roster vehicles die in combat first).
       # The phase now spawns 10 fresh side-2 vehicles in the empty side-3 box
       # at f=1020 and self-destructs those.
       find    = "	if (selfDCountdown > 0) {`n		if ((selfDCountdown -= 1) == 0) {"
       repl    = "	if (selfDCountdown > 0 && gs->frameNum <= 600) {`n		if ((selfDCountdown -= 1) == 0) {"
       # MEASURED 2 Sep 2026: exit 1, 961 of 1653 blocks differ, first #B EV 1200.
       # Box census: S 1080 = 58 units in both runs; S 1200 = 48 ctl (exactly the
       # 10 armed vehicles detonated ~f=1180) vs 58 brk. (control
       # runs-v3/20260902-100429-check vs broken runs-v3/20260902-100651-quick)
       # VERIFIED 2 Sep 2026 by citation (handoff item 9): selfDCountdown =
       # udTable.GetInt("selfDestructCountdown", 5) (UnitDef.cpp:438); armcom.lua:49 and
       # corcom.lua:49 set selfdestructcountdown = 5, i.e. 150 frames at 30 fps.
       expectedKinds = @('f', 'pc', 'u', 'wpn', 't', 'w', 'mt', 'q', 'sel', 'cmd', 'p', 'selsorted', 'selcount', 'ids', 'FeatureCreated', 'FeatureDestroyed', 'UnitDamaged/64', 'oldSlowUpPos', 'xdir', 'ydir', 'zdir', 'visible', 'heading', 'midPos', 'relAimPos', 'relMidPos', 'absWeaponPos', 'oldUpdatePos', 'relAimFromPos', 'relWeaponMuzzlePos', 'orderTarget->id', 'physicalState', 'SleepingThreads', 'centerNormals', 'faceNormals', 'genState', 'heightmap', 'smoothMesh', 'SYNCRESPONSE')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'armed self-destructs never fire; the 10-unit detonation wave vanishes from liveness and event records' },
