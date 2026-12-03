    @{ name    = 'E7-selfd-death-blast-suppressed'
       cluster = 'E7 - large explosions / shock fronts; commander detonations'
       collector = 'S f-records of the corpse row beside the blast, plus liveness and event records'
       file    = 'rts\Sim\Units\Unit.cpp'
       find    = @"
	if (wd != nullptr) {{
		assert(da != nullptr);
"@
       repl    = @"
	if (wd != nullptr && !(gs->frameNum > 600 && selfDestruct)) {{
		assert(da != nullptr);
"@
       # THE PROVING BUILD. Requires the com-blast-beside-the-corpse-row content (same day; teleporting ONTO the row crushed 36 corpses identically in both runs). MEASURED: exit 1, 1009 of 1653 blocks, first at EV 660; corpse row S720 = 9 ctl vs 49 brk (row intact plus the commanders own wrecks). Control runs-v3-20260902-131239-check vs broken runs-v3-20260902-131457-quick.
       expectedKinds = @('f', 'pc', 'u', 'wpn', 'p', 'mt', 't', 'rp', 'w', 'cmd', 'q', 'sel', 'los', 'FeatureCreated', 'FeatureDestroyed', 'selsorted', 'UnitCommand/64', 'ids', 'UnitCmdDone', 'UnitDestroyed', 'UnitSeismicPing', 'UnitDamaged/64', 'grp', 'UnitLeftLos', 'UnitEnteredLos', 'selcount', 'UnitIdle', 'UnitLeftRadar', 'UnitEnteredRadar', 'GroupChanged', 'UnitLeftAir', 'xdir', 'zdir', 'midPos', 'ydir', 'absWeaponPos', 'oldSlowUpPos', 'oldUpdatePos', 'heading', 'relAimPos', 'relMidPos', 'relWeaponMuzzlePos', 'relAimFromPos', 'visible', 'physicalState', 'SleepingThreads', 'centerNormals', 'faceNormals', 'genState', 'heightmap', 'smoothMesh', 'orderTarget->id', 'WaitingThreads', 'SYNCRESPONSE')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)   # 1 Oct 2026 (ruling 37): UnitLeftWater trimmed - unmoved today, side effects of 8 Sep (restored_cause.txt); the case's own record moves (logs/reprove)
       sigName = 'selfd detonations never fire: the corpse row survives and commander wrecks appear' },
