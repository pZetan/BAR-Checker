# C2-VIEW, spectator icons (25 Sep 2026, rebuilt 26 Sep 2026, third form): "Spectator team0 -> team1 -> team0 with fullview
# off and distinct LOS/radar: actual typed/radar icons after accepted viewpoint refresh". The base recomputes a unit''s icon
# type (the typed icon for a unit the viewed ally team sees or has seen, the default radar icon otherwise, or none) in
# UnitDrawerData.cpp UpdateCurrentUnitIcon (unit->currentIconIndex), called on the unit''s LOS and radar events, at its
# creation and on a change of the local player''s team (PlayerChanged, :725-729). MEASURED 26 Sep 2026 (the second form,
# PlayerChanged alone skipped): PASS against pin b2 - the ally-team change also raises the units'' LOS / radar events, which
# refresh the type by the other call sites. THIS BUILD keeps every icon type as it stands past frame 300: UpdateCurrentUnitIcon
# returns at once for a unit that already carries an icon, whatever the trigger. The checker''s scene (chk3_oracle.lua
# ''gui2-c2view'', the ''c2icons'' hold at 670): a COMMANDER of team 1 at the icon spot (typed icon size 1.84 against the
# default ring 1.0), team 3''s radar 1500 north, the spectator switching from full view to team 3 with full view off at 640:
# the base draws the radar ring (''icon c2icons A 12x12''), this build the kept commander icon.
# 30 Sep 2026 (review row 59, the operator's answer 18): the world-view icon line never moved under this build (the sweep
# of 27 Sep 2026 and the runs of 30 Sep 2026: the engine draws a radar-only unit's icon at its radar error position) - the
# record is the MINIMAP's icons at the same hold ('minimap c2icons classes <set>', chk3-run.ps1: the red and green classes
# over the minimap region, blobs of six). Healthy: none (MEASURED on three captures of 30 Sep 2026: red 0, green 0); this
# build: the kept typed icons on the minimap (the 27 Sep sweep's capture: red 191, green 74 pixels). Proved 20260930-225931-check.
@{
name = 'C2-view-player-changed-icons-not-refreshed'
file = 'rts\Rendering\Units\UnitDrawerData.cpp'
target = 'spring'
expectedExit = 1
expectedKinds = @('minimap')   # MEASURED 30 Sep 2026, runs-v3/20260930-225931-check (gui2 cap 'minimap c2icons classes'); until then the build passed (27 Sep 2026: the world-view icon line, see above)
cluster = 'C2-VIEW spectator icons: the icon types not refreshed after a change of the viewed team'
collector = 'gui2''s ''minimap c2icons classes <set>'' line of the c2icons capture (base: none; the world-view ''icon'' line stays, unmoved by this build)'
find = @('void CUnitDrawerData::UpdateCurrentUnitIcon(const CUnit* unit)
{
	RECOIL_DETAILED_TRACY_ZONE;
')
repl = @('void CUnitDrawerData::UpdateCurrentUnitIcon(const CUnit* unit)
{
	RECOIL_DETAILED_TRACY_ZONE;
	// ONE FAULT (C2-VIEW spectator icons, 26 Sep 2026): past frame 300 a unit that carries an icon keeps it, whatever the trigger
	if (gs->frameNum >= 300 && unit->currentIconIndex != icon::INVALID_ICON_INDEX)
		return;
')
}
