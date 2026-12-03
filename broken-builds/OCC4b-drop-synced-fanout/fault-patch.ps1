    @{ name    = 'OCC4b-drop-synced-fanout'
       cluster = 'OC-C4b (of the 18) - a park gate defers the SYNCED fan-out (''or not at all'')'
       collector = 'EV: the delivery is lost while the damage itself still lands'
       file    = 'rts\Sim\Units\Unit.cpp'
       find    = '		eventHandler.UnitDamaged(this, attacker, baseDamage, weaponDefID, projectileID, isParalyzer);'
       repl    = '		if (!(gs->frameNum > 600 && (id % 3) == 0)) eventHandler.UnitDamaged(this, attacker, baseDamage, weaponDefID, projectileID, isParalyzer);'
       sig     = { param($ctl, $run) ((Count-EvPrefix $run 'UnitDamaged/') -lt (Count-EvPrefix $ctl 'UnitDamaged/')) -and ((Count-SyncedDiff $ctl $run) -eq 0) }
       expectedKinds = @('UnitDamaged/64')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'deliveries lost (87->79) while the synced projection stays BIT-IDENTICAL' },
