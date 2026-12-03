    @{ name    = 'W10-salvoleft-write-dropped'
       cluster = 'sim-units#3 / W10 - Spring.SetUnitWeaponState writes of salvoLeft/nextSalvo carry no WakeWeaponWalk; a slept unit never fires the written salvo'
       collector = 'S/U p records (projectile id, position, velocity, owner, team, intercepted, ttl; chk3_oracle.lua:216-221) vs embedded baseline'
       file    = 'rts\Lua\LuaSyncedCtrl.cpp'
       # The row's mechanism was [MISSING]: the f=1080 weapon-state phase wrote
       # reloadState only, and only on side-1 bots - dead code, because side 1 is
       # team-dead by f=1080 (zero team-0 units at the S 1080 checkpoint). This
       # session added the workload (chk3_oracle.lua f=1080 phase: salvoLeft=2 and
       # nextSalvo=f+59 on up to 80 live side-2 vehicles/aa/bots, keeping line 865
       # in place) and re-baselined. Base ticks UpdateSalvo at f=1139: Shot runs,
       # projectiles spawn one frame before the S/U 1140 snapshot, salvo drains.
       # This fault drops the engine-side salvoLeft write after f=600, emulating a
       # write that lands in a world whose weapon walk never wakes: the forced
       # salvo simply never fires. gs resolves in this TU (used at :1053).
       find    = 'weapon->salvoLeft = lua_toint(L, index + 1);'
       repl    = 'weapon->salvoLeft = (gs->frameNum > 600) ? weapon->salvoLeft : lua_toint(L, index + 1);'
       # NO EXECUTABLE PREDICATE BY DESIGN.  A per-case pass/fail predicate is
       # 'special-case verdict machinery per finding', which readme.md names as a
       # recurring violation to guard against.  Detection is the wrapper's blind
       # digest comparison against the embedded baseline; the attribution numbers
       # are recorded in the row's Broken Build Evidence cell in
       # coverage-mapping-vetted.csv.  Measured here with broken-builds\measure.py
       # plus a positional diff of #B S 1140: control 40 p lines vs broken 0 (and
       # U 1140 likewise 40 vs 0), sibling u/ulife/f/t/ally/los/hm/ph/w lines all
       # identical in that block, all blocks identical before S 1140; wrapper FAIL
       # exit 1, 558 of 1653 blocks differ (control runs-v3/20260902-025644-check
       # vs broken runs-v3/20260902-030046-quick).
       expectedKinds = @('f', 'pc', 'u', 'wpn', 'w', 'q', 'p', 'cmd', 'mt', 'FeatureCreated', 'FeatureDestroyed', 'UnitDamaged/64', 'absWeaponPos', 'midPos', 'relAimFromPos', 'relWeaponMuzzlePos', 'relAimPos', 'relMidPos', 'xdir', 'ydir', 'zdir', 'SleepingThreads', 'genState', 'SYNCRESPONSE')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'S/U p records lose the forced-salvo projectiles at the f=1140 checkpoint' },
