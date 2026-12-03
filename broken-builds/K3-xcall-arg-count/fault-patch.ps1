    @{ name    = 'K3-xcall-arg-count'
       cluster = 'K3 - cross-VM XCall argument handling'
       collector = 'EVNET: the XCall record, which stores select(#, ...) - the arg count'
       file    = 'rts\Lua\LuaHandle.cpp'
       # The CROSS-VM branch specifically (srcState != L), which is what K3 names. The
       # oracle records the received argument count and the baseline reads 'XCall 4000'
       # - K3's 'huge arg counts'. One argument short is 3999 and the line differs.
       find    = '		const bool failed = !RunCallIn(L, funcHash, srcCount, LUA_MULTRET);'
       repl    = '		const bool failed = !RunCallIn(L, funcHash, (gs->frameNum > 600) ? (srcCount - 1) : srcCount, LUA_MULTRET);'
       # MEASURED: the injection did not CHANGE this record, it made it VANISH - the
       # cross-VM path broke and the oracle's XCall never arrived. The first version of
       # this signature required both sides present and differing, so a stronger
       # detection than the one predicted scored NOT SEEN and the case came back
       # DETECTED-UNATTRIBUTED. A record that disappears is a difference.
       sig     = { param($ctl, $run)
                   $a = Get-RecLine $ctl 'XCall'
                   $b = Get-RecLine $run 'XCall'
                   (($a -ne '') -or ($b -ne '')) -and ($a -ne $b) }
       expectedKinds = @('FeatureCreated', 'FeatureDestroyed', 'UnitDestroyed', 'XCall')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'the XCall record carries a different argument count' },

