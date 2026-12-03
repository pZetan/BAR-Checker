    @{ name    = 'W4-selected-but-never-emitted'
       cluster = 'A3F016 / SEL-4 / game-rest#2 - a unit reads back as SELECTED that the emitted selection never contains'
       collector = 'L stream: the dead-ID readers GetSelectedUnits / Sorted / Counts / IsUnitSelected every checkpoint'
       file    = 'rts\Lua\LuaUnsyncedRead.cpp'
       # W4's own override text is "a unit shown selected but never emitted", so the
       # injection makes IsUnitSelected answer true for units the selection does not hold.
       # The signature is deliberately two-sided: the per-unit flag must MOVE while the
       # emitted 'sel' list stays PUT. A case where both moved would just be a changed
       # selection, which is a different defect and already covered elsewhere.
       find    = '	lua_pushboolean(L, selUnits.find(unit->id) != selUnits.end());'
       repl    = '	lua_pushboolean(L, selUnits.find(unit->id) != selUnits.end() || (gs->frameNum > 600 && (unit->id % 97) == 0));'
       sig     = { param($ctl, $run)
                   ((Count-SelFlagDiff $ctl $run) -gt 0) -and
                   ((Get-SelList $ctl) -eq (Get-SelList $run)) }
       expectedKinds = @('u')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'IsUnitSelected flipped for units the emitted sel list never carried' },

