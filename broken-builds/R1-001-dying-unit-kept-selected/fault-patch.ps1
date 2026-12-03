    @{ name    = 'R1-001-dying-unit-kept-selected'
       cluster = 'R1-001 Dead selected unit dereferenced by selection readers - manifestation 1: the removal at death is lost, so a unit that dies while selected is still reported by the selection readers while its death sequence runs (garbage ids downstream)'
       collector = "the per-leg block's selection lines in chk3_oracle.lua projectPerLeg - the existing 'sel <count>' plus 'selids' (GetSelectedUnits), 'seldefs' (GetSelectedUnitsSorted, defid:count) and 'seltally' (GetSelectedUnitsCounts, defid:count), read when the S block arrives inside the synced GameFrame, BEFORE the unsynced churn reselects - vs this leg's embedded baseline"
       file    = 'rts\Game\SelectedUnitsHandler.cpp'
       # On the base engine + stock BAR content a unit leaves the selection at its
       # UnitDestroyed event: luarules/gadgets/unit_dead.lua:18 calls
       # Spring.SetUnitNoSelect, and LuaUnsyncedCtrl.cpp:2313 answers with
       # CSelectedUnitsHandler::RemoveUnit (measured: probe run 20260905-015936-quick,
       # still selected in the first synced handler, gone in the first unsynced one).
       # This fault makes RemoveUnit inert past f=600, so a churn-selected unit the
       # synced half kills stays in the set until DependentDied erases it at deletion
       # (SelectedUnitsHandler.cpp:728). No scripted content was added for it: the
       # existing f=900 'kill-selected' (A5) and f=960 'recycle' phases kill selected
       # team-0 units with a death sequence, and the per-leg record is taken between
       # the synced kill and the churn's reselect in the same frame.
       find    = '	if (selectedUnits.erase(unit->id)) {'
       repl    = '	if (gs->frameNum <= 600 && selectedUnits.erase(unit->id)) {'
       # MEASURED 5 Sep 2026 (control runs-v3/20260905-064412-check vs broken
       # runs-v3/20260905-064645-quick): '#B PERLEG 900' sel 4 -> 7, selids
       # '10127,12191,20515,26224' -> '3266,8535,10127,12191,19885,20515,26224',
       # seldefs and seltally '19:1,143:1,181:2' -> '19:1,71:2,143:1,181:2,182:1';
       # '#B PERLEG 960' sel 4 -> 13, selids 4 ids -> 13 ids, seldefs/seltally
       # '19:3,71:1' -> '17:1,19:4,52:1,71:2,143:1,182:3,225:1'. Every other block
       # identical (UI file: all blocks identical), 0 missing, engine exit 0.
       # Wrapper: "QUICK (incomplete): FAIL - block 'chk_results|#B PERLEG 900' differs
       # [2 differ, 0 missing, 0 extra of 1654; by stream: chk_results=2] kinds:
       # chk_results[sel=4 seldefs=4 selids=4 seltally=4]", exit 1.
       expectedKinds = @('sel', 'seldefs', 'selids', 'seltally')   # record kinds this build must move (copied from the FAIL line's kinds: part)
       sigName = 'dying units stay in the per-leg selection record at PERLEG 900 and 960; nothing crashes' },
