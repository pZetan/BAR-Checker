# B17 / N07 (25 Sep 2026): "Transported-building ghost policy and pool/list lifetime ... one delayed unlink past real
# final-reference retirement". The base retires a dead building's ghost when its ally team sees the site again
# (CUnitDrawerData::UpdateGhostedBuildings, UnitDrawerData.cpp:231-250 -> RemoveDeadGhost :732-741: the last reference
# dropped, the decal told, the pooled object freed, the list entry unlinked). THIS BUILD keeps a reference past the
# retirement: every ghost freed by RemoveDeadGhost is remembered with its list, and the next UpdateGhostedBuildings pass links
# it into that list again before walking it - so the freed object is drawn from its freed storage (the drawer walks the
# lists after the update), seen again, "retired" again (a DecRef on freed storage), unlinked, and relinked next pass: a
# stale ghost that never leaves the site, or garbage and a crash once the pool reuses the slot. The checker's player leg
# captures the site after the reveal ('plghost2': 'ghost plghost2 at none' on the base) - a ghost still drawn at the
# site gives 'A', or the exit-code arm fires.
@{
name = 'B17-retired-ghost-relisted'
file = 'rts\Rendering\Units\UnitDrawerData.cpp'
target = 'spring'
expectedExit = 1
expectedKinds = @()   # MEASURED 26 Sep 2026 against pin b11e (run 20260926-004708-check): the player leg EXITS -1073741819 (an access violation) after its first hold, the relisted ghost drawn from freed storage - the exit-code arm; no record kind can be asked of a leg that died (the sweep judge takes the exit alone)
cluster = 'B17 / N07: a retired ghost relisted after its final reference went - drawn from freed storage'
collector = "the player leg's 'plghost2' capture (box colours / sat / lit) and the exit-code arm"
find = @('void CUnitDrawerData::UpdateGhostedBuildings()
{
	RECOIL_DETAILED_TRACY_ZONE;
',
'void CUnitDrawerData::RemoveDeadGhost(GhostSolidObject* gso, std::vector<GhostSolidObject*>& dgb, int index)
{
	if (!gso->DecRef()) {
		groundDecals->GhostDestroyed(gso);
		ghostMemPool.free(gso);
	}
')
repl = @('// ONE FAULT (B17 / N07, 25 Sep 2026): the ghosts retired by RemoveDeadGhost, each with its list, linked again next pass
static std::vector<std::pair<GhostSolidObject*, std::vector<GhostSolidObject*>*>> n07Retired;
void CUnitDrawerData::UpdateGhostedBuildings()
{
	RECOIL_DETAILED_TRACY_ZONE;
	// ONE FAULT (B17 / N07): a reference kept past the retirement - the freed ghost listed again before the walk
	for (auto& r : n07Retired) {
		if (std::find(r.second->begin(), r.second->end(), r.first) == r.second->end())
			r.second->push_back(r.first);
	}
',
'void CUnitDrawerData::RemoveDeadGhost(GhostSolidObject* gso, std::vector<GhostSolidObject*>& dgb, int index)
{
	if (!gso->DecRef()) {
		groundDecals->GhostDestroyed(gso);
		ghostMemPool.free(gso);
		// ONE FAULT (B17 / N07): remembered past its retirement (see UpdateGhostedBuildings)
		bool known = false;
		for (auto& r : n07Retired) known = known || (r.first == gso);
		if (!known) n07Retired.emplace_back(gso, &dgb);
	}
')
}
