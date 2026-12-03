    @{ name    = 'W19-given-args-post-transfer'
       cluster = 'O070 / FW-W19 - a transfer event carries the POST-transfer team where the pre-transfer value belongs'
       collector = 'EV UnitGiven argument list (u d t oldteam)'
       file    = 'rts\Sim\Units\Unit.cpp'
       # The finding stated literally: pass newteam where oldteam belongs, so a
       # subscriber reading at drain time sees the post-transfer value and the
       # transfer becomes invisible in the argument list. The COUNT is untouched -
       # only the arguments move - which is why the signature compares the lines.
       find    = '	eventHandler.UnitGiven(this, oldteam, newteam);'
       repl    = '	eventHandler.UnitGiven(this, newteam, newteam);'
       sig     = { param($ctl, $run)
                   $a = Get-GivenArgs $ctl
                   $b = Get-GivenArgs $run
                   (($a -ne '') -or ($b -ne '')) -and ($a -ne $b) }
       expectedKinds = @('UnitGiven')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'the UnitGiven argument list carries the post-transfer team' },

    # ------------------------------------------------------------------ P4-2
    # P0-1 named FIVE claimed-detected items with no CAPABLE collector: O071, O058
    # and trigger rows E4, K1, K3. The item allowed 'a targeted injection each, or
    # reclassifying'. These are the injections. All three collectors DO exist in the
    # pinned oracles - what was never shown is that any of them DETECTS anything, and
    # each records a value that no COUNT-based signature could check.
