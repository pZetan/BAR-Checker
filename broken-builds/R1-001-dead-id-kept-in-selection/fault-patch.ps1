    @{ name    = 'R1-001-dead-id-kept-in-selection'
       cluster = 'R1-001 Dead selected unit dereferenced by selection readers - manifestation 2: the removal at death is lost AND the death dependence is dropped, so a unit that dies while selected stays in the set after its object is freed and the selection readers resolve a null pointer'
       collector = "process exit code + stream completeness (the wrapper's FAIL-EXIT arm and 'short output = FAIL'); the readers are the engine's own cursor path (CGuiHandler::SetCursorIcon -> GetDefaultCommand -> CSelectedUnitsHandler::GetDefaultCmd, run from CGame::UpdateUnsynced on every leg, headless included) and the LuaUI per-frame reads in chk3_oracle_ui.lua past f=600 (GetSelectedUnitsSorted / Counts / GetDefaultCommand / GetCurrentTooltip), whose access violation the engine turns into a failed GameFrame callin that removes the L view"
       file    = 'rts\Game\SelectedUnitsHandler.cpp'
       # On the base engine + stock BAR content a dying unit leaves the selection at
       # its UnitDestroyed event (luarules/gadgets/unit_dead.lua:18 -> Spring.SetUnitNoSelect
       # -> LuaUnsyncedCtrl.cpp:2313 -> RemoveUnit) and, if that were lost, at
       # deletion through the DEPENDENCE_SELECTED death dependence (DependentDied,
       # SelectedUnitsHandler.cpp:728). Either line alone keeps the set clean:
       # R1-001-dying-unit-kept-selected loses only the first and never crashes, and
       # R1-001-death-dependence-only (FAILED-ATTEMPT.md) loses only the second and
       # moves nothing. The freed-id manifestation therefore needs both lost in one
       # statement: RemoveUnit drops the dependence and returns without erasing the id
       # past f=600 - the candidate's "removal deferred while the unit handler drops
       # the unit at once" with "death dependences not registered for selected units".
       find    = '	if (selectedUnits.erase(unit->id)) {'
       repl    = "	if (gs->frameNum > 600) { DeleteDeathDependence(unit, DEPENDENCE_SELECTED); return; }`n	if (selectedUnits.erase(unit->id)) {"
       # MEASURED 5 Sep 2026 against control runs-v3/20260905-064412-check (final
       # content). Quick, runs-v3/20260905-070147-quick (headless exe rebuilt last, so
       # the symbols are current): h1 FAIL-EXIT(-1003) at f=617, the first churn-selected
       # combat death freed past f=600; access violation at SelectedUnitsHandler.cpp:889
       # CSelectedUnitsHandler::GetDefaultCmd <- GuiHandler.cpp:1715 GetDefaultCommand <-
       # GuiHandler.cpp:1133 SetCursorIcon <- GuiHandler.cpp:1051 Update <- Game.cpp:1405
       # UpdateUnsynced <- Game.cpp:1436 Draw (trace line numbers); UI stream ends at
       # '#B L 600'; measure.py SYNCED-FILE S=210 U=210 PERLEG=210, UI-FILE L=210 EV=210
       # (all missing after the crash); wrapper 'QUICK RESULT: FAIL-EXIT(-1003)', exit 1.
       # Full matrix with both binaries (-Mode check -HeadlessExe spring-broken-headless.exe
       # -GuiExe spring-broken.exe), runs-v3/20260905-064900-check: h1/h4/h32/gui all
       # 'FAIL (FAIL-EXIT(-1003))', OVERALL FAIL exit 1; h4/h32/gui first lose the L view
       # at f=618 ('Error in GameFrame(): <function>' + 'Removed widget: BAR-Checker v3
       # UI Oracle' - the per-frame GetSelectedUnitsSorted on the freed id, translated
       # to a Lua error), then die at f=645/645/678; gui symbolized at
       # SelectedUnitsHandler.cpp:889 GetDefaultCmd. That run took 472 s wall: the gui
       # binary's crash handler shows a modal "Spring: Unhandled exception" box that
       # blocks exit until dismissed, or until the wrapper's per-leg timeout kills the
       # process ($TimeoutMinutes = 10, chk3-run.ps1:1131) - a 4-leg run of this case
       # needs an operator, or the 10-minute wait, for the gui leg.
       # No expectedKinds: a FAIL-EXIT verdict carries no 'kinds:' part.
       sigName = 'freed selected ids dereferenced: process death (FAIL-EXIT) on every leg, L view removed first on h4/h32/gui' },
