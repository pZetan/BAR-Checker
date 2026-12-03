    @{ name    = 'R1-064-adjustheightmap-offset'
       cluster = 'R1-064 Terrain deformation during combat - the adjust half: Spring.AdjustHeightMap adds 8 elmos more than asked over its rectangle, so the f=360 terraform content raises the ground there and under the units standing on it'
       collector = 'the ''hmt'' line (25 synced heightmap samples inside the terraform rectangle, chk3_oracle.lua) and the per-leg ''uhmt'' line (the unsynced copy at the same points), plus the S/U ''u'' lines of the units standing there, compared per-leg against the embedded baseline'
       file    = 'rts\Lua\LuaSyncedCtrl.cpp'
       # LuaSyncedCtrl::AdjustHeightMap (LuaSyncedCtrl.cpp:6338) adds the requested height to every
       # heightmap vertex of its rectangle through readMap->AddHeight (:6351). The build adds 8.0f more.
       # Guard-free on purpose: the oracle's only call is the f=360 'terraform' phase
       # (Spring.AdjustHeightMap(3000, 1300, 3200, 1500, -20)), below the f=600 guard, and BAR's other
       # caller (map_waterlevel.lua) acts only when the map_waterlevel modoption is non-zero (default 0,
       # not set in chk3-startscript.txt). Checker addition (6 Sep 2026): the 16 x 16 'hm' grid (spacing
       # 768 elmos) had no sample inside x 2900-3300, z 1200-1600 and was identical between control and
       # this build; the 'hmt' / 'uhmt' lines sample that rectangle at 100-elmo spacing (measured live:
       # hmt moves from -83.6 to -44.9 at S 360 on the base engine).
       find    = '			readMap->AddHeight((z * mapDims.mapxp1) + x, height);'
       repl    = '			readMap->AddHeight((z * mapDims.mapxp1) + x, height + 8.0f);'
       # MEASURED 6 Sep 2026 (the retained 5 Sep build re-run with the new 'hmt'/'uhmt' records), -Mode quick
       # -HeadlessExe spring-broken-headless.exe, runs-v3/20260906-060558-quick vs control
       # runs-v3/20260906-055535-check: at '#B S 360' the hmt samples inside the adjusted rectangle read
       # -56.879661560 against the control's -64.879661560 at (3000,1300) and (3100,1400), -50.879661560
       # against -54.879661560 at (3200,1500), while the levelled-only samples (2900, ...) stay -44.879661560
       # in both; the same at every later checkpoint; 1082 of 1658 blocks differ (chk_results=751
       # chk_results_ui=321 dumps 10), 0 missing; kinds chk_results[... hmt=430 uhmt=428 u=114546 ...];
       # wrapper "QUICK (incomplete): FAIL - block 'chk_results_ui|#B EV 420' differs", exit 1. (First
       # measured 5 Sep 2026 through the units parked there alone, runs-v3/20260906-005347-quick, hm grid
       # identical.)
       # 30 Sep 2026 (the operator, question 13 of the same day): 'uhmt' leaves the list - the unsynced heightmap record is the
       # paused END read since C1 (commit 81b55417; unsynced against synced of the same drained frame), and the drawn copy
       # mirrors the wrong heights by design, so it reads 'unequal none' as the base does (runs-v3/20260930-152525-quick:
       # hmt=164 and u still move, FAIL from '#B L 420').
       expectedKinds = @('hmt', 'u')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'AdjustHeightMap adds 8 elmos too many: the hmt samples of the adjusted area and the units parked on it stand 8 higher from S 360 / S 420 on' },
