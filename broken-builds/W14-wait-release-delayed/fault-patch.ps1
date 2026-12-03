    @{ name    = 'W14-wait-release-delayed'
       cluster = 'O100 / C8 / game-pipeline#8 / FW-W14 / O082 - the frame a WAIT command is released on moves'
       collector = 'E-view / S command queues, where the WAIT release frame is visible per unit'
       file    = 'rts\Sim\Units\CommandAI\CommandAI.cpp'
       # O100's collector says the WAIT RELEASE FRAME is what is visible per unit, and the
       # trigger is the f=420/480 waits family going on and off. So the injection moves
       # exactly that: past f=420 the release is skipped on every third frame, so each
       # WAIT sits in the queue a frame or two longer than it should. Nothing else about
       # the command is touched - it still releases, just later, which is the finding.
       find    = '	else if (commandQue.front().GetID() == CMD_WAIT) {
		waitCommandsAI.RemoveWaitCommand(owner, commandQue.front());'
       repl    = '	else if (commandQue.front().GetID() == CMD_WAIT && !(gs->frameNum > 420 && (gs->frameNum % 3) == 0)) {
		waitCommandsAI.RemoveWaitCommand(owner, commandQue.front());'
       sig     = { param($ctl, $run)
                   (Count-CmdQueueDiff $ctl $run) -gt 0 }
       expectedKinds = @('f', 'pc', 'u', 'wpn', 'p', 'mt', 'rp', 't', 'cmd', 'w', 'q', 'sel', 'ulife', 'los', 'FeatureCreated', 'FeatureDestroyed', 'ids', 'selsorted', 'selcount', 'UnitCmdDone', 'UnitEnteredLos', 'UnitEnteredRadar', 'UnitDestroyed', 'UnitLeftLos', 'UnitDamaged/64', 'UnitCommand/64', 'UnitLeftRadar', 'UnitSeismicPing', 'grp', 'UnitIdle', 'GroupChanged', 'UnitEnteredAir', 'UnitLeftAir', 'midPos', 'xdir', 'zdir', 'absWeaponPos', 'oldSlowUpPos', 'oldUpdatePos', 'heading', 'ydir', 'relWeaponMuzzlePos', 'relAimFromPos', 'visible', 'relAimPos', 'relMidPos', 'physicalState', 'SleepingThreads', 'centerNormals', 'faceNormals', 'genState', 'heightmap', 'orderTarget->id', 'smoothMesh', 'WaitingThreads', 'SYNCRESPONSE')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)   # 1 Oct 2026 (ruling 37): umf trimmed - unmoved today, side effects of 8 Sep (restored_cause.txt); the case's own record moves (logs/reprove)
       sigName = 'a WAIT stayed in the recorded queue past the frame it is released on' },

