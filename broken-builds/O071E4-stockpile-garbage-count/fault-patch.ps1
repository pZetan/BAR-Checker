    @{ name    = 'O071E4-stockpile-garbage-count'
       cluster = 'O071 / E4 - garbage stockpile values handed to Lua'
       collector = 'EV: the StockpileChanged argument list (u d t w oldCount newCount)'
       file    = 'rts\Sim\Weapons\Weapon.cpp'
       # THE BUILD-COMPLETION SITE, not the fire site. eventHandler.StockpileChanged
       # appears twice in this file and only this one runs in the scripted timeline -
       # the recorded line is 'StockpileChanged 27878 17 0 1 0 1', an increment 0->1.
       # The two are told apart by indentation: three tabs here, two at the fire site.
       find    = '			eventHandler.StockpileChanged(owner, this, oldCount);'
       repl    = '			eventHandler.StockpileChanged(owner, this, oldCount + 7);'
       sig     = { param($ctl, $run)
                   $a = Get-RecLine $ctl 'StockpileChanged'
                   $b = Get-RecLine $run 'StockpileChanged'
                   (($a -ne '') -or ($b -ne '')) -and ($a -ne $b) }
       expectedKinds = @('StockpileChanged')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'the StockpileChanged argument list carries a different oldCount' },

