    @{ name    = 'UMF-unitmovefailed-delivery-suppressed'
       cluster = 'CODE-ENUMERATED row 720 - movement-failure deliveries (UnitMoveFailed)'
       collector = "'umf <unit> <def> <team>' lines flushed into the S block at the next checkpoint (synced half, chk3_oracle.lua) vs embedded baseline"
       file    = 'rts\Sim\MoveTypes\GroundMoveType.cpp'
       find    = "	eventHandler.UnitMoveFailed(owner);"
       repl    = "	if (gs->frameNum <= 600) eventHandler.UnitMoveFailed(owner);"
       # CGroundMoveType::Fail's single dispatch (GroundMoveType.cpp:2501): past f=600 the
       # move still fails (progressState Failed, :2499) but nothing is delivered.
       # CONTENT (3 Sep 2026): the row's widget record could never fire - the engine hands
       # UnitMoveFailed to a Lua handle only for defs on its watch list
       # (LuaHandle.cpp:1965-1972) and Script.SetWatchUnit is synced-only
       # (LuaHandleSynced.cpp:478); BAR's gadget handler lists the callin as optional
       # and leaves it commented out (luarules/gadgets.lua:228-232). The oracle's synced
       # half now registers every roster def, defines the callin on the real global
       # table the handler exposes (gadgets.lua:602) and calls Script.UpdateCallIn.
       # Baseline: 21 umf lines per leg, identical on all four legs - 15 natural
       # failures of the drowned side-3 units at S 300/360 and 6 after f=600 (the f=630
       # 'move-fail' phase's side-2 bots at S 720/900/1020, one natural at S 1260).
       # MEASURED 3 Sep 2026: exit 1, exactly 4 of 1653 blocks differ - '#B S 720',
       # '#B S 900', '#B S 1020', '#B S 1260' - each losing only its umf lines (21 ctl vs
       # 15 brk; the 15 pre-600 lines stay); every other line and every other block
       # identical; all ph lines ok. (control baseline-v3 of runs-v3/20260903-000222-check
       # vs broken runs-v3/20260903-004552-quick)
       expectedKinds = @('umf')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'post-600 move-failure deliveries vanish while the failed moves themselves are unchanged' },
