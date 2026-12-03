    @{ name    = 'R1-082-setunitrulesparam-refused-once'
       cluster = 'R1-082 Lua errors raised during the run - the refused-call half: the first Spring.SetUnitRulesParam call after f=600 raises a Lua error, so a stock gadget''s callin errors where the base engine raises none'
       collector = 'the ''#B DIAGPERLEG 0'' block: every Error-level console kind of the leg with its count (''err <count> <kind>'', digits normalised, sorted by count then text; chk3-run.ps1), compared per-leg against the embedded baseline; the aborted callin also moves the record its work feeds'
       file    = 'rts\Lua\LuaSyncedCtrl.cpp'
       # LuaSyncedCtrl::SetUnitRulesParam (LuaSyncedCtrl.cpp:1677) is called continuously by BAR's
       # gadgets. Past f=600 the build refuses the first call with luaL_error, once, whichever unit it is
       # for, which surfaces as a '[LuaRules::RunCallInTraceback] error=2 (LUA_ERRRUN) callin=...' console
       # line. gs resolves in this TU. A first variant refused the call for unit ids divisible by 101; it
       # fired only on content that R1-055's unsynced path requests had perturbed and was inert once that
       # content was corrected (see R1-082-setunitrulesparam-errors/FAILED-ATTEMPT.md). Checker addition
       # (chk3-run.ps1): the Error-only diagnostics block, measured stable across 20 base-engine leg files
       # before being compared (one kind, count 1, on every leg).
       find    = 'int LuaSyncedCtrl::SetUnitRulesParam(lua_State* L)' + [char]10 + '{' + [char]10 + '	CUnit* unit = ParseUnit(L, __func__, 1);' + [char]10 + '' + [char]10 + '	if (unit == nullptr)' + [char]10 + '		return 0;'
       repl    = 'int LuaSyncedCtrl::SetUnitRulesParam(lua_State* L)' + [char]10 + '{' + [char]10 + '	CUnit* unit = ParseUnit(L, __func__, 1);' + [char]10 + '' + [char]10 + '	if (unit == nullptr)' + [char]10 + '		return 0;' + [char]10 + '	static bool chkRefused = false; if (gs->frameNum > 600 && !chkRefused) { chkRefused = true; luaL_error(L, \"chk probe: rules param refused\"); }'
       # MEASURED 6 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260906-061456-quick
       # vs control runs-v3/20260906-055535-check: the first SetUnitRulesParam call past f=600 comes from the
       # shield-effects gadget's ShieldPreDamaged callin at f=601 and is refused - console '[f=0000601]
       # Error: [LuaRules::RunCallInTraceback] error=2 (LUA_ERRRUN) callin=ShieldPreDamaged trace=[Internal
       # Lua error: Call failure] [string "LuaRules/Gadgets/gfx_unit_shield_effects.lua"]:138: chk probe:
       # rules param refused' (one line in the whole run); '#B DIAGPERLEG 0' gains 'err 1 Error:
       # [LuaRules::RunCallInTraceback] error=N (LUA_ERRRUN) callin=ShieldPreDamaged trace=...' beside the
       # control's single 'err 1 Error: [ResortProfilesRaw] ...' line; exactly 1 of 1658 blocks differs
       # (diagerr=1), every record identical; wrapper "QUICK (incomplete): FAIL - block 'diagerr|#B
       # DIAGPERLEG 0' differs [1 differ, 0 missing, 0 extra of 1658; by stream: diagerr=1] kinds:
       # diagerr[err=1]", exit 1.
       expectedKinds = @('err')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'the first SetUnitRulesParam call past f=600 is refused: a LuaRules callin error kind appears in DIAGPERLEG where the control has one non-Lua error kind' },
