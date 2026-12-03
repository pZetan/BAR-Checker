    @{ name    = 'E7-large-death-blast-suppressed'
       cluster = 'E7 - large explosions / shock fronts; commander detonations'
       collector = 'S f-records of the corpse row beside the blast, plus liveness and event records'
       file    = 'rts\Sim\Units\Unit.cpp'
       find    = @"
	if (wd != nullptr) {{
		assert(da != nullptr);
"@
       repl    = @"
	if (wd != nullptr && !(gs->frameNum > 600 && da->damageAreaOfEffect > 300.0f)) {{
		assert(da != nullptr);
"@
       # REBUILT 2 Sep 2026 (handoff item 8). The first build gated on
       # da->damageAreaOfEffect > 600.0f and ran 1653 blocks identical; that was a
       # no-op, not a measurement: WeaponDef.cpp:71 declares damageAreaOfEffect with
       # .scaleValue(0.5f), so commanderExplosion's areaOfEffect 700 is stored as 350
       # and the gate never fired. The gate is now 300, below the stored value; its
       # exe was deleted 3 Sep 2026 at the user's direction; the attempt is recorded in this note.
       # Unit.cpp:499 picks da (selfd or death damages) and :501 is the patched gate;
       # the f=660 com-blast phase (chk3_oracle.lua:931-949) detonates the commanders
       # beside the corpse row at z 2000, x 2900-3060.
       # MEASURED 2 Sep 2026: exit 1, 822 of 1653 blocks, first '#B S 660' / '#B EV 660'
       # (11 earlier S blocks identical); corpse row (x 2900-3070, z 2000) 21 ctl vs 21
       # brk at S 600, 42 vs 21 at S 660, 0 vs 21 at S 720 and S 780 - the row survives
       # the suppressed blast; all ph lines ok. (control baseline-v3 of
       # runs-v3/20260902-203636-check vs broken runs-v3/20260902-214623-quick)
       expectedKinds = @('f', 'pc', 'u', 'wpn', 'p', 'mt', 'rp', 't', 'w', 'cmd', 'q', 'sel', 'los', 'FeatureCreated', 'FeatureDestroyed', 'selsorted', 'ids', 'UnitCmdDone', 'UnitDestroyed', 'UnitCommand/64', 'UnitSeismicPing', 'UnitDamaged/64', 'grp', 'UnitLeftLos', 'UnitEnteredLos', 'selcount', 'UnitLeftRadar', 'UnitIdle', 'GroupChanged', 'UnitEnteredRadar', 'UnitLeftAir', 'UnitLeftWater', 'zdir', 'xdir', 'midPos', 'ydir', 'relAimPos', 'relMidPos', 'absWeaponPos', 'oldSlowUpPos', 'oldUpdatePos', 'heading', 'relWeaponMuzzlePos', 'relAimFromPos', 'SleepingThreads', 'centerNormals', 'faceNormals', 'genState', 'heightmap', 'physicalState', 'smoothMesh', 'orderTarget->id', 'visible', 'WaitingThreads', 'SYNCRESPONSE')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'large death blasts never fire: the corpse row beside the com-blast survives' },
