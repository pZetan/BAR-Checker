    @{ name    = 'R1-012-transportee-death-bookkeeping-lost'
       cluster = 'R1-012 Transport deliveries with a dying transportee - the transport keeps a destroyed transportee in its cargo bookkeeping (CUnit::TransporteeKilled skipped), so later cargo reads and the transport''s own release path work on a freed object'
       collector = 'the S/U ''u'' lines and the ''#B EV'' deliveries from the first checkpoint after the loaded bot''s death at f=4590, compared by the wrapper against the embedded baseline; the wrapper''s exit-code arm on every leg'
       file    = 'rts\Sim\Units\Unit.cpp'
       # CUnit::TransporteeKilled (Unit.cpp:833) runs from the transport's death dependence when a
       # loaded unit is deleted and removes it from transportedUnits. Past f=200 the removal is skipped,
       # so the freed unit stays listed (the retained build of 5 Sep 2026; its guard is above the f=200
       # transport content and the fault first has a loaded death to act on at f=4590). Content
       # (chk3_oracle.lua, 6 Sep 2026): the f=4560 'late-transport-pair' phase creates one bot and one
       # transport for the GAIA team at the hm grid sample (0.5/16, 15.5/16) of the map (land, +576;
       # flattenGround = false) and attaches the bot with force; the f=4590 'transportee-death' phase
       # destroys the bot with reclaimed = true while it is loaded; the f=4620 'late-transport-death'
       # phase then destroys the transport, so its release path walks the cargo bookkeeping (the idea's
       # "destroy the loaded transport" step) - measured first without it (runs-v3/20260906-013411-quick,
       # 20260906-013627-check): the build left every recorded delivery and unit line identical and moved
       # only the SYNCRESPONSE checksum (NETPERLEG 33), because nothing consumed the stale entry before
       # END_FRAME. Gaia because every player team is
       # dead by then and a dead team's unit limit is 0 (TeamHandler.cpp:233, CreateUnit returns nil
       # without an error - measured on a first version). Placed after the last scripted phase (f=1250)
       # so nothing earlier moves: the sweep of the restored content (6 Sep 2026 00:47, 146 cases)
       # deviated only on this case, and the sweep after the content (below) on none. Measured in the
       # baseline run runs-v3/20260906-012857-baseline: 'UnitCreated 9235 182 12', 'UnitCreated 30012 34
       # 12', 'UnitLoaded 9235 182 12 30012' at EV 4560, 'UnitDestroyed 9235 182 12 nil nil nil' in the
       # block ending 4620, 176 -> 175 u lines, h1 and gui identical. The withdrawn 5 Sep content
       # (destroying transport 2's cargo at f=300) had moved the collateral kinds of twelve existing
       # builds; its measurements (runs-v3/20260905-224158-quick, 20260905-224338-check) are void.
       find    = '	if (iter == transportedUnits.end())' + [char]10 + '		return;' + [char]10 + '' + [char]10 + '	const CUnit* unit = iter->unit;'
       repl    = '	if (iter == transportedUnits.end())' + [char]10 + '		return;' + [char]10 + '' + [char]10 + '	if (gs->frameNum > 200) return; const CUnit* unit = iter->unit;'
       # MEASURED 6 Sep 2026 against control runs-v3/20260906-014209-check. Quick, -Mode quick
       # -HeadlessExe spring-broken-headless.exe, runs-v3/20260906-014432-quick: every block up to 12990
       # identical; 'ph 13020 late-transport-death ok' -> 'ph 13020 late-transport-death FAILED' (the
       # Spring.DestroyUnit of the transport whose cargo list still holds the destroyed bot raises an
       # error, caught by the phase's pcall); the transport 30012 survives to the end ('u 30012 34 12 12
       # 384.000000000 616.594299316 11904.000000000 ...' present at S 13080 and S 13200, 175 u lines
       # against the control's 174); '#B EV 13020' loses 'UnitDestroyed 30012 34 12 nil nil nil' and the
       # four wreck lines 'FeatureCreated 29530 12', 'FeatureCreated 23645 12', 'FeatureCreated 8815 12',
       # 'FeatureCreated 24585 12'; 18 of 1654 blocks differ (chk_results=10 chk_results_ui=7 net=1), 0
       # missing; kinds chk_results[pc=356 f=340 wpn=40 t=12 q=8 w=8 los=6 u=6 ph=2 mt=1 ulife=1]
       # chk_results_ui[pc=178 FeatureCreated=28 FeatureDestroyed=28 u=3 UnitDestroyed=1]
       # net[SYNCRESPONSE=2]; wrapper "QUICK (incomplete): FAIL - block 'chk_results_ui|#B EV 13020'
       # differs", exit 1. Full matrix with both binaries (-Mode check -HeadlessExe
       # spring-broken-headless.exe -GuiExe spring-broken.exe), runs-v3/20260906-014652-check: every leg
       # RAN exit=0 and FAILs on '#B EV 13020' with the same 18 blocks (h1 of 1654, h4/h32/gui of 1652),
       # no crash on the rendered leg, leg-agreement 1370 blocks per pair, 'OVERALL: FAIL', exit 1.
       # RE-MEASURED 7 Sep 2026 on the 4800-frame timeline (END 13200 -> 4800, the late window moved to f=4560): runs-v3/20260907-190357-quick vs control runs-v3/20260907-185930-check: the pair now at f=4560, the bot's death at 4590, the transport's at 4620; first divergent '#B EV 4620', 17 of 766 blocks (chk_results=10 chk_results_ui=6 net=1); every declared kind moved; wall 76.2 s.
       expectedKinds = @('u', 'UnitDestroyed', 'ph')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'a destroyed transportee stays in the transport bookkeeping: the transport''s own destruction at f=13020 fails, it survives to the end and its UnitDestroyed delivery never arrives' },
