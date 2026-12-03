    @{ name    = 'G7-draw-context-unit-read-crashes'
       cluster = 'G7 - widget polling at volume; a draw-context unit read crashes'
       collector = "gui-leg UI-stream completeness ('short output = FAIL'): the LuaUI DrawWorld read storm (chk3_oracle_ui.lua:378-384) hits the fault, the engine turns the access fault into a failed DrawWorld callin and the widget handler removes the L view, so chk_results_ui stops"
       file    = 'rts\Lua\LuaSyncedRead.cpp'
       target  = 'spring'    # gui binary only: DrawWorld never runs headless
       find    = "	return (GetSolidObjectPosition(L, ParseUnit(L, __func__, 1), false));"
       repl    = "	if (GetLuaContextData(L)->drawingEnabled && gs->frameNum > 600) return *(volatile int*)nullptr;
	return (GetSolidObjectPosition(L, ParseUnit(L, __func__, 1), false));"
       # Confined by the context's drawingEnabled flag (LuaContextData.h:86, set only
       # inside draw callins) plus the f>600 guard, so only the gui leg's draw path
       # can reach it; GetSolidObjectPosition null-checks, hence the direct deref.
       # Run: -Mode check -GuiExe spring-broken.exe (4 legs).
       # MEASURED 2 Sep 2026: OVERALL FAIL exit 1; gui console f=622 'Error:
       # [LuaRules::RunCallInTraceback] error=-1 (LUA_ERRNOIDEA) callin=DrawWorld
       # trace=[Internal Lua error: Call failure]', 'Error in DrawWorld(): <function>',
       # 'Removed widget: BAR-Checker v3 UI Oracle'; BAR's unsynced DrawWorld callins
       # then fail every draw (2051 diagnostics lines); gui UI stream 43 blocks vs 779
       # -> 'gui: FAIL - MISSING block chk_results_ui|#B EV 660 (short output = FAIL)
       # [2 differ, 736 missing, 0 extra of 1651]'; gui synced stream complete (843),
       # gui process exit=0 dumps=2; h1/h4/h32 PASS; leg-agreement h1/gui=36-then-missing.
       # (control runs-v3/20260902-144438-check vs broken runs-v3/20260902-165059-check)
       expectedKinds = @('pc', 'u', 'cmd', 'ids', 'PlayerChanged', 'FeatureCreated', 'FeatureDestroyed', 'TeamDied', 'UnitCmdDone', 'UnitDestroyed', 'UnitIdle', 'UnitCreated', 'UnitFinished', 'UnitEnteredWater', 'UnitEnteredLos', 'UnitEnteredRadar', 'gs', 'sel', 'selcount', 'selsorted', 'UnitLeftLos', 'UnitLeftRadar', 'GroupChanged', 'UnitCommand/64', 'UnitDamaged/64', 'RecvLuaMsg', 'UnitSeismicPing', 'grp', 'UnitEnteredAir', 'UnitLeftWater', 'UnitLeftAir', 'UnitFromFactory', 'UnitStunned', 'GameOver', 'StockpileChanged', 'WidgetInit', 'XCall')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'gui UI stream stops after EV 600; headless legs untouched' },
