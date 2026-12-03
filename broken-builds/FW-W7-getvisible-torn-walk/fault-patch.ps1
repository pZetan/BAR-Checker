    @{ name    = 'FW-W7-getvisible-torn-walk'
       cluster = 'FW-W7 / W7 - GetVisible*/ScreenRect and the dedup queries walk live quadfield state on main beside a mutating worker; torn iteration/UAF is a client crash'
       collector = 'external process exit and result-stream completeness (the wrapper''s crash-class arms); no in-run value is recorded for this route'
       file    = 'rts\Lua\LuaUnsyncedRead.cpp'
       # CHECKER-SIDE FIX CAME FIRST. Nothing called the GetVisible*/ScreenRect
       # route: this build against the PRE-change checker ran full-length PASS,
       # 1653 blocks identical (runs-v3/20260902-065454-quick). chk3_oracle_ui.lua
       # widget:GameFrame now calls GetVisibleUnits/GetVisibleFeatures/
       # GetUnitsInScreenRectangle every frame past f=600, results DISCARDED (the
       # :330 stability gate forbids recording draw-side VALUES, not calling).
       # GUARD-FREE by necessity: gs does not resolve in LuaUnsyncedRead.cpp
       # (zero gs-> uses in the TU); the f>600 gating lives in the Lua content.
       find    = "int LuaUnsyncedRead::GetVisibleUnits(lua_State* L)`n{"
       repl    = "int LuaUnsyncedRead::GetVisibleUnits(lua_State* L)`n{`n`t{ volatile int* w7torn = nullptr; *w7torn = 31; }"
       # MEASURED 2 Sep 2026: against the new content the oracle widget died at
       # exactly f=601 - the first frame the content calls the route
       # ('[f=0000601] Removed widget: BAR-Checker v3 UI Oracle'; the engine's
       # callin guard converts the access violation into widget removal, the
       # process itself survives) - and the wrapper FAILed exit 1 via the
       # declared completeness arm: MISSING chk_results_ui '#B EV 660', 736
       # missing + 2 differing of 1653, chk_results (synced) moved 0 blocks
       # (control runs-v3/20260902-065938-check vs broken
       # runs-v3/20260902-070207-quick).
       expectedKinds = @('pc', 'u', 'cmd', 'ids', 'PlayerChanged', 'FeatureCreated', 'FeatureDestroyed', 'TeamDied', 'UnitCmdDone', 'UnitDestroyed', 'UnitIdle', 'UnitCreated', 'UnitFinished', 'UnitEnteredWater', 'UnitEnteredLos', 'UnitEnteredRadar', 'gs', 'sel', 'selcount', 'selsorted', 'UnitLeftLos', 'UnitLeftRadar', 'GroupChanged', 'UnitCommand/64', 'UnitDamaged/64', 'RecvLuaMsg', 'UnitSeismicPing', 'grp', 'UnitEnteredAir', 'UnitLeftWater', 'UnitLeftAir', 'UnitFromFactory', 'UnitStunned', 'GameOver', 'StockpileChanged', 'WidgetInit', 'XCall')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'the ui result stream truncates at the first f>600 checkpoint; completeness arm FAIL, sim untouched' },
