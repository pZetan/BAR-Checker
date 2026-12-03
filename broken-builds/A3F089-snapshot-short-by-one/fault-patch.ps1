    @{ name    = 'A3F089-snapshot-short-by-one'
       cluster = 'A3F089 - the U/L command-queue SNAPSHOT diverges from the real commandAI queue'
       collector = 'cmd records: E holds the REAL commandAI queue, U and L hold the boundary snapshot'
       file    = 'rts\Lua\LuaSyncedRead.cpp'
       # The four-view design carries this directly, so the injection targets the SNAPSHOT
       # side only: the Lua getter returns one command fewer after f=600 while the engine's
       # own queue - and the E-view dump of it - is untouched. That is the divergence the
       # cluster names, produced without touching the sim.
       find    = '	if (cmdsTable && (numCmds != 0)) {
		// *get wants the actual commands
		PackCommandQueue(L, *queue, numCmds);'
       repl    = '	if (cmdsTable && (numCmds != 0)) {
		// *get wants the actual commands
		PackCommandQueue(L, *queue, (gs->frameNum > 600 && numCmds > 1) ? numCmds - 1 : numCmds);'
       sig     = { param($ctl, $run)
                   $a = Count-CmdRecords $ctl
                   $b = Count-CmdRecords $run
                   ($a -gt 0) -and ($b -gt 0) -and ($a -ne $b) }
       expectedKinds = @('cmd')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'the snapshot cmd record count fell while the real queue was untouched' },

