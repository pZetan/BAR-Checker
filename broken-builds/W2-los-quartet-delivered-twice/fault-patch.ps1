    @{ name    = 'W2-los-quartet-delivered-twice'
       cluster = 'rendering-map#2 - an LOS-quartet event is delivered twice where base delivers it once'
       collector = 'EV raw GamePaused / AddConsoleLine / TeamDied / LOS-quartet event lines - a double delivery is two lines where base has one'
       file    = 'rts\Sim\Units\Unit.cpp'
       # rendering-map#2's collector lists FOUR event families and its trigger
       # includes 'LOS transitions throughout'. The two proven W2 cases double
       # GamePaused and TeamDied; this one doubles the LOS quartet, which is the
       # family this finding's own trigger names and which neither of those touches.
       # Every 23rd unit id past f=600 raises UnitEnteredLos twice - literally 'two
       # lines where base has one'.
       find    = '				eventHandler.UnitEnteredLos(this, at);'
       repl    = '				eventHandler.UnitEnteredLos(this, at); if (gs->frameNum > 600 && (id % 23) == 0) eventHandler.UnitEnteredLos(this, at);'
       sig     = { param($ctl, $run)
                   $a = Count-EvPrefix $ctl 'UnitEnteredLos '
                   $b = Count-EvPrefix $run 'UnitEnteredLos '
                   ($a -ge 0) -and ($b -ge 0) -and ($b -gt $a) }
       expectedKinds = @('UnitEnteredLos')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'the UnitEnteredLos line count rose - a delivery arrived twice' },

