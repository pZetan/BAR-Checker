    @{ name    = 'O097-idpool-extract-skips-first-free'
       cluster = 'O097 / A3F015 / FW-W23 / A4 - ids are genuinely recycled; the pool decides which id a new unit takes'
       collector = 'L-stream u/sel/ids records (selected flag + current command) vs embedded baseline'
       file    = 'rts\Sim\Misc\SimObjectIDPool.cpp'
       # The prior W23 case faulted the READ side (LuaSyncedRead team accessor). This one
       # faults the pool itself: ExtractID hands out the SECOND free id instead of the
       # first, so every unit/feature spawned after f=600 - including all 126 units of the
       # f=960 'recycle' wave (chk3_oracle.lua:840-854) - carries a different id than
       # baseline. Semantically valid ids (still drawn from freeIDs, invariants intact),
       # so no crash; the id-to-unit mapping across the recycling wave is what moves.
       # gs resolves via GlobalSynced.h, already included in this TU.
       find    = 'const auto it = freeIDs.begin();'
       repl    = 'auto it = freeIDs.begin(); if (gs->frameNum > 600 && freeIDs.size() > 1) ++it;'
       # NO EXECUTABLE PREDICATE BY DESIGN.  A per-case pass/fail predicate is
       # 'special-case verdict machinery per finding', which readme.md names as a
       # recurring violation to guard against: it is written knowing the fault, so it
       # can report success while the checker itself sees nothing - the vacuous-green
       # failure that D6-invert-air-los-mode and W13-los-grid-allyteam-skipped both hit
       # (each declared the los grid as target and moved only the LOS-quartet events).
       # Detection is the wrapper's blind digest comparison against the embedded
       # baseline; the attribution numbers are recorded in the row's Broken Build
       # Evidence cell in coverage-mapping-vetted.csv.  Measured here with
       # broken-builds\measure.py plus a positional diff of the u lines in #B L 960:
       # 9771 moved u lines across 210 of 221 L blocks, 129 of 201 at the f=960 wave,
       # 0 moved lines for sel/selsorted/selcount/grp/gs, all blocks identical to f=600.
       expectedKinds = @('f', 'pc', 'u', 'wpn', 'mt', 'w', 'p', 'q', 'cmd', 'ulife', 'rp', 'FeatureCreated', 'FeatureDestroyed', 'UnitDestroyed', 'UnitCmdDone', 'UnitCreated', 'UnitFinished', 'UnitIdle', 'UnitEnteredWater', 'ids', 'sel', 'UnitEnteredRadar', 'UnitEnteredLos', 'UnitCommand/64', 'UnitSeismicPing', 'UnitLeftRadar', 'UnitDamaged/64', 'UnitEnteredAir', 'UnitFromFactory', 'midPos', 'absWeaponPos', 'oldSlowUpPos', 'oldUpdatePos', 'xdir', 'zdir', 'heading', 'ydir', 'relWeaponMuzzlePos', 'relAimFromPos', 'SleepingThreads', 'genState', 'SYNCRESPONSE')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'L-stream u/ids records carry a different id set from the f=960 wave onward' },
