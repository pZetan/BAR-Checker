    @{ name    = 'W1-qtpfs-search-batch-membership'
       cluster = 'QTPFS-1-registry-mutation-under-live-readers - which searches are in the open batch this frame changes'
       # ONLY ONE OF THE TWO W1 MEMBERS CAN BE NAMED HERE, and that is a defect in the id
       # convention rather than in this case. The other id is
       # 'QTPFS-1/2-open-search-window-batch-membership' - it CONTAINS A SLASH, which is
       # the character cluster strings use to SEPARATE ids. GATE 6 duly split it and
       # reported '2-open-search-window-batch-membership' as a fabricated id. The
       # injection exercises both findings; only one of them is expressible.
       collector = 'S/U GetUnitMoveTypeData currwaypoint/nextwaypoint (added by P3-4); E-view moveType goalPos/currWayPoint/nextWayPoint per unit'
       file    = 'rts\Sim\Path\QTPFS\PathManager.cpp'
       # These two W1 members are about WHICH searches sit in the open batch when it is
       # executed, and about the registry being mutated while readers are live. The
       # injection changes exactly that: past f=600, every seventh frame does not ready
       # its queued searches, so the batch executed that frame has different membership
       # and the affected units carry last frame's waypoints. It is a DEFERRAL, not a
       # drop - the next frame readies them - so no unit is left without a path.
       # Reuses Count-WaypointDiff, the same signature the proven W1-stale-waypoint case
       # uses, because the collector these two name is the same one.
       find    = 'void QTPFS::PathManager::ExecuteQueuedSearches() {
	ZoneScoped;

	ReadyQueuedSearches();'
       repl    = 'void QTPFS::PathManager::ExecuteQueuedSearches() {
	ZoneScoped;

	if (!(gs->frameNum > 600 && (gs->frameNum % 7) == 0)) ReadyQueuedSearches();'
       sig     = { param($ctl, $run)
                   (Count-WaypointDiff $ctl $run) -gt 0 }
       expectedKinds = @('f', 'pc', 'u', 'wpn', 'p', 'mt', 't', 'w', 'q', 'rp', 'cmd', 'FeatureCreated', 'sel', 'selsorted', 'FeatureDestroyed', 'UnitCommand/64', 'ids', 'UnitSeismicPing', 'UnitDamaged/64', 'UnitCmdDone', 'UnitLeftLos', 'UnitEnteredLos', 'UnitDestroyed', 'UnitIdle', 'midPos', 'xdir', 'zdir', 'absWeaponPos', 'oldSlowUpPos', 'oldUpdatePos', 'heading', 'ydir', 'relWeaponMuzzlePos', 'relAimFromPos', 'visible', 'relAimPos', 'relMidPos', 'SleepingThreads', 'genState', 'orderTarget->id', 'physicalState', 'WaitingThreads', 'SYNCRESPONSE')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'the mt waypoint columns moved for units whose search missed its batch' },

