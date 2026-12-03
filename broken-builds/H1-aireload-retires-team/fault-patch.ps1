    @{ name    = 'H1-aireload-retires-team'
       cluster = 'H1 - AI destroyed/reloaded mid-run; the reload command retires the team instead of only reloading its controller'
       collector = "raw TeamDied deliveries in #B EV (chk3_oracle_ui.lua:133) and the S-stream t record / u records of the AI team (chk3_oracle.lua:241-247, :159)"
       file    = 'rts\Game\UnsyncedGameCommands.cpp'
       find    = "			clientNet->Send(CBaseNetProtocol::Get().SendAIStateChanged(gu->myPlayerNum, skirmishAIId, SKIRMAISTATE_RELOADING));"
       repl    = "			if (gs->frameNum > 600) teamToKill->Died(false);
			clientNet->Send(CBaseNetProtocol::Get().SendAIStateChanged(gu->myPlayerNum, skirmishAIId, SKIRMAISTATE_RELOADING));"
       # Sits in the AIReload executor's reload branch, which runs on the frame the
       # oracle issues 'aireload 1' (f=1170, unsynced half, chk3_oracle.lua:1367), so
       # the retirement lands deterministically - unlike the reload's own DEAD
       # message, which arrives net-timed near the S 1200 boundary. Died(false) is
       # the engine's abnormal-death path (Game.cpp:1047 uses it at teardown): raises
       # TeamDied, demotes players, marks the team dead, skips KillAIs.
       # A first attempt with Died(true) crashed at f=1172 (KillAIs flagged the AI a
       # second time behind the reload's own DestroySkirmishAI - access violation,
       # FAIL-EXIT(-1003)) and was discarded unrecorded.
       # MEASURED 2 Sep 2026: exit 1, 1018 of 1653 blocks, first divergent block
       # '#B S 1200' (20 earlier S blocks identical); 'TeamDied 1' moved from
       # '#B EV 1260' (control) to '#B EV 1200'; 't 1' at S 1200 reads units=147
       # maxUnits=0 isDead=1 against control units=187 maxUnits=2000 isDead=0, and
       # 107 vs 167 units at S 1260; the reload itself still completed
       # (DestroySkirmishAI f=1170, CreateSkirmishAI f=1171); all 141 ph lines
       # identical; GameOver still once; process exit 0, dumps 2.
       # (control runs-v3/20260902-144438-check vs broken runs-v3/20260902-170626-quick)
       expectedKinds = @('f', 'pc', 'u', 'wpn', 't', 'w', 'q', 'sel', 'mt', 'cmd', 'ulife', 'p', 'FeatureCreated', 'selsorted', 'selcount', 'FeatureDestroyed', 'UnitCmdDone', 'UnitCreated', 'UnitDestroyed', 'UnitEnteredLos', 'UnitEnteredRadar', 'UnitEnteredWater', 'UnitFinished', 'UnitIdle', 'ids', 'UnitCommand/64', 'PlayerChanged', 'midPos', 'relAimPos', 'relMidPos', 'xdir', 'zdir', 'ydir', 'absWeaponPos', 'oldSlowUpPos', 'relAimFromPos', 'relWeaponMuzzlePos', 'SleepingThreads', 'genState', 'AI_STATE_CHANGED', 'SYNCRESPONSE')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)   # 1 Oct 2026 (ruling 37): oldUpdatePos, heading trimmed - unmoved today, side effects of 8 Sep (restored_cause.txt); the case's own record moves (logs/reprove)
       sigName = 'TeamDied 1 lands in EV 1200; team 1 dead and shrinking at S 1200' },
