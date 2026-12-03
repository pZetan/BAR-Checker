    @{ name    = 'D5-crashing-state-refused'
       cluster = 'D5 - aircraft shot down: CRASHING transition at a death frame'
       collector = 'S/U/L liveness+position records and EV deliveries from the f=520 shootdown on'
       file    = 'rts\Sim\MoveTypes\StrafeAirMoveType.cpp'
       find    = @"
void CStrafeAirMoveType::SetState(AAirMoveType::AircraftState newState)
{{
	RECOIL_DETAILED_TRACY_ZONE;
"@
       repl    = @"
void CStrafeAirMoveType::SetState(AAirMoveType::AircraftState newState)
{{
	RECOIL_DETAILED_TRACY_ZONE;
	if (newState == AIRCRAFT_CRASHING && gs->frameNum > 100) return;
"@
       # THE PROVING BUILD: refuses AIRCRAFT_CRASHING at the convergence point of both engine entry paths. MEASURED 2 Sep 2026: exit 1, 831 of 1653 blocks, first #B EV 540; S 540 u records 592 ctl vs 590 brk (the two crashing bombers exist only in control). Requires the f=520 shootdown phase (denser content, same day). Control runs-v3/20260902-112202-check vs broken runs-v3/20260902-112422-quick.
       expectedKinds = @('f', 'pc', 'u', 'wpn', 'p', 'mt', 'rp', 't', 'cmd', 'w', 'q', 'sel', 'los', 'ulife', 'umf', 'FeatureCreated', 'FeatureDestroyed', 'ids', 'selsorted', 'selcount', 'UnitCmdDone', 'UnitDestroyed', 'UnitDamaged/64', 'UnitCommand/64', 'UnitLeftLos', 'UnitEnteredLos', 'UnitLeftRadar', 'UnitEnteredRadar', 'UnitSeismicPing', 'grp', 'UnitIdle', 'UnitEnteredAir', 'GroupChanged', 'UnitLeftAir', 'midPos', 'zdir', 'xdir', 'absWeaponPos', 'oldUpdatePos', 'oldSlowUpPos', 'heading', 'ydir', 'relWeaponMuzzlePos', 'relAimFromPos', 'relAimPos', 'relMidPos', 'visible', 'physicalState', 'SleepingThreads', 'centerNormals', 'faceNormals', 'genState', 'heightmap', 'smoothMesh', 'orderTarget->id', 'WaitingThreads', 'SYNCRESPONSE')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'shot-down bombers never spiral; liveness and event records move from EV 540 on' },
