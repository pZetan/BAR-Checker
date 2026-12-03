    @{ name    = 'W21-suppress-groupchanged'
       cluster = 'O002 / O099 / A3F017 / A3F090 / O096 / A3F019 / FW-W21 / C1 - a group-membership change is not delivered'
       collector = 'EVPERLEG GroupChanged (164 records) + the L-stream group readers'
       file    = 'rts\Game\UI\Groups\GroupHandler.cpp'
       # The cluster's collector names 'raw GroupChanged / SelectionChanged lines'
       # plus GetGroupList/GetGroupUnits. Suppressing half the deliveries past f=600
       # removes lines the block counts, which is the finding's own shape: a
       # membership change the UI layer never hears about.
       find    = '			eventHandler.GroupChanged(i);'
       # NO FRAME GUARD, deliberately: GroupHandler.cpp does not include
       # GlobalSynced.h and never references gs, so the usual 'gs->frameNum > N'
       # guard would not compile. Suppressing by group id parity is guard-free,
       # deterministic, and halves the delivery count - which is what the
       # signature reads. GATE 7 proves an anchor RESOLVES; it cannot prove a
       # replacement COMPILES, and this would have failed the build to find out.
       repl    = '			if ((i % 2) == 0) eventHandler.GroupChanged(i);'
       sig     = { param($ctl, $run)
                   (Count-Ev $run 'GroupChanged') -lt (Count-Ev $ctl 'GroupChanged') }
       expectedKinds = @('GroupChanged')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'GroupChanged line count reduced - deliveries were suppressed' },

