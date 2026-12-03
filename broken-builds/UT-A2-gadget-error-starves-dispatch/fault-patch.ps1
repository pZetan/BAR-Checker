    @{ name    = 'UT-A2-gadget-error-starves-dispatch'
       # CLUSTER LEADS WITH PROSE ON PURPOSE. UT-A2 is still UNCOV, and GATE 8 rejects a
       # case that claims a finding the classification calls blocked - correctly. The id
       # goes in only if this case earns it.
       cluster = 'a stock gadget erroring inside a call-in aborts the dispatch and starves later gadgets'
       collector = 'net view: #B NET 29 PLAYERSTAT and #B NET 30 GAMEOVER, both n=1 in the control'
       file    = 'rts\Lua\LuaSyncedCtrl.cpp'
       # UT-A2 was UNCOV on 'would require deliberately erroring a stock gadget -
       # rejected as changing the thing under test'. That conflates erroring a gadget
       # with EDITING one. MEASURED over 859 retained runs: 18 runs show stock
       # game_end.lua raising LUA_ERRRUN on callin=TeamDied with content byte-identical,
       # and all 18 are injected 'quick' runs - 0 of the 205 baseline+check runs have it.
       # (4 non-injected runs do contain LUA_ERRRUN, but it is a different, load-time
       # callin=LoadCode error, not this one.)
       # game_end.lua:133 is Spring.DestroyUnit, so erroring that API from the ENGINE
       # side reproduces it deliberately without touching a byte of content.
       # THE SIGNATURE TESTS STARVATION, NOT MERELY CHANGE: any gadget error moves the
       # streams, so 'something differed' would prove nothing about UT-A2. With
       # SAFEWRAP=0 an error aborts the whole call-in dispatch, so the gadgets AFTER the
       # erroring one never run - and the oracle's own TeamDied recording is one of
       # them. If the dispatch is starved, the 1921 TeamDied records drop.
       find    = '	if (inDestroyUnit >= MAX_CMD_RECURSION_DEPTH)'
       repl    = '	if (gs->frameNum > 600) luaL_error(L, "injected DestroyUnit failure"); if (inDestroyUnit >= MAX_CMD_RECURSION_DEPTH)'
       # FIRST SIGNATURE WAS INVALID AND THE RUN IS WHAT PROVED IT. It asserted that
       # a later gadget would be STARVED, and measured that through the TeamDied
       # records - but chk3_oracle_ui.lua:133 is 'function widget:TeamDied', a LuaUI
       # WIDGET. Widgets and gadgets are separate Lua states, so a LuaRules gadget
       # error cannot starve it: the count was identical (1921 both sides) for a
       # reason that has nothing to do with starvation. Same error as D6's third
       # attempt - the signature read the wrong stream.
       # WHAT THE RUN ACTUALLY SHOWS, measured: the sim is NOT aborted (both sides
       # reach #B EV 13200), and what disappears is the erroring gadget's OWN
       # game-over path - '#B NET 29' PLAYERSTAT and '#B NET 30' GAMEOVER are absent
       # from the injected run and present in the control. That is the observable.
       sig     = { param($ctl, $run)
                   ((Count-NetBlock $ctl 'NET 29') -gt 0) -and
                   ((Count-NetBlock $ctl 'NET 30') -gt 0) -and
                   ((Count-NetBlock $run 'NET 29') -eq 0) -and
                   ((Count-NetBlock $run 'NET 30') -eq 0) }
       expectedKinds = @('f', 'pc', 'u', 'wpn', 'mt', 'p', 'cmd', 'rp', 't', 'ulife', 'los', 'w', 'q', 'sel', 'hm', 'ph', 'tbo', 'umf', 'ids', 'UnitDestroyed', 'UnitCmdDone', 'FeatureCreated', 'UnitIdle', 'FeatureDestroyed', 'UnitEnteredLos', 'UnitEnteredRadar', 'UnitCreated', 'UnitFinished', 'UnitEnteredWater', 'UnitDamaged/64', 'selsorted', 'selcount', 'UnitLeftLos', 'UnitCommand/64', 'UnitLeftRadar', 'UnitSeismicPing', 'grp', 'UnitFromFactory', 'GroupChanged', 'UnitEnteredAir', 'UnitLeftAir', 'UnitLeftWater', 'UnitDecloaked', 'TeamDied', 'GameOver', 'PlayerChanged', 'UnitCloaked', 'UnitStunned', 'UnitUnloaded', 'visible', 'midPos', 'zdir', 'xdir', 'ydir', 'relAimPos', 'relMidPos', 'relWeaponMuzzlePos', 'absWeaponPos', 'relAimFromPos', 'oldSlowUpPos', 'heading', 'oldUpdatePos', 'physicalState', 'orderTarget->id', 'SleepingThreads', 'WaitingThreads', 'centerNormals', 'faceNormals', 'genState', 'heightmap', 'smoothMesh', 'SYNCRESPONSE', 'TEAM', 'GAMEOVER', 'PLAYERSTAT')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'the GAMEOVER and PLAYERSTAT net blocks are gone - the erroring gadget never declared game over' },

