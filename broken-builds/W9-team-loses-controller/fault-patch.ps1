    @{ name    = 'W9-team-loses-controller'
       cluster = 'O116 / O111 / A3F031 / FW-W9 - a team''s skirmish AI is not reported as present'
       collector = 'the #B AI block: ai <team> <0|1> at checkpoints f<=540 (P3-10)'
       file    = 'rts\ExternalAI\SkirmishAIHandler.cpp'
       # This is the finding stated almost literally - 'a team silently losing its
       # controller'. GetSkirmishAIsInTeam returns empty for team 2, so GetAIInfo
       # returns nothing and the oracle records 'ai 2 0' where the baseline has
       # 'ai 2 1'. It also VALIDATES P3-10: that collector read constant zero on
       # every leg of every run before it was moved, so it could not have caught
       # this defect at all. No frame guard - this file has no gs.
       find    = '			if (aiData.team != teamId)'
              # The first version appended '|| aiData.team == 2' AFTER the closing
       # parenthesis, producing 'if (...) || ...' - a syntax error the build
       # rejected in 3.4 seconds. Loud and cheap, which is the right failure, but
       # GATE 7 cannot catch it: it checks that an anchor resolves and that a
       # repl referencing gs sits in a file that knows gs. General C++ validity
       # is the compiler's job and there is no substitute for running it.
       repl    = '			if (aiData.team != teamId || aiData.team == 2)'
       sig     = { param($ctl, $run)
                   (Count-AiPresent $run) -lt (Count-AiPresent $ctl) }
       expectedKinds = @('f', 'pc', 'u', 'wpn', 'p', 'mt', 'rp', 'cmd', 't', 'w', 'q', 'hm', 'sel', 'ulife', 'los', 'ai', 'umf', 'FeatureCreated', 'FeatureDestroyed', 'ids', 'selsorted', 'selcount', 'UnitCmdDone', 'UnitDestroyed', 'UnitEnteredLos', 'UnitCommand/64', 'UnitEnteredRadar', 'UnitDamaged/64', 'UnitLeftLos', 'UnitLeftRadar', 'UnitIdle', 'grp', 'UnitSeismicPing', 'UnitFinished', 'UnitEnteredAir', 'UnitEnteredWater', 'UnitLeftAir', 'GroupChanged', 'UnitFromFactory', 'UnitLeftWater', 'PlayerChanged', 'midPos', 'xdir', 'zdir', 'ydir', 'absWeaponPos', 'oldSlowUpPos', 'oldUpdatePos', 'heading', 'relWeaponMuzzlePos', 'relAimPos', 'relMidPos', 'relAimFromPos', 'visible', 'physicalState', 'SleepingThreads', 'centerNormals', 'faceNormals', 'genState', 'heightmap', 'smoothMesh', 'orderTarget->id', 'WaitingThreads', 'AI_STATE_CHANGED', 'SYNCRESPONSE')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)   # 1 Oct 2026 (ruling 37): UnitCreated trimmed - unmoved today, side effects of 8 Sep (restored_cause.txt); the case's own record moves (logs/reprove)
       sigName = 'fewer teams report a controller in the #B AI block' },

