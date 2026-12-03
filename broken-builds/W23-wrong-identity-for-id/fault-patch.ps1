    @{ name    = 'W23-wrong-identity-for-id'
       cluster = 'O097 / A3F015 / FW-W23 / O046 / A3F077 / FW-R9 / O095 / OC-C5 - id reuse: the identity resolved for a unit id is wrong'
       collector = 'S/U/L unit projection - the (id, defID, team) tuple'
       file    = 'rts\Lua\LuaSyncedRead.cpp'
       # A READ-ONLY accessor is the right target here. W23 is 'the identity a caller
       # resolves for an id is wrong', and corrupting the read reproduces exactly that
       # observable without destabilising the sim - an id-pool defect would more likely
       # crash, which detects via FAIL-EXIT and attributes to nothing.
       # Guarded at f>840, the recycling wave these findings name, and limited to one
       # unit in five so the blast radius stays readable.
       find    = '	lua_pushnumber(L, unit->team);'
       repl    = '	lua_pushnumber(L, (gs->frameNum > 840 && (unit->id % 5) == 0) ? (unit->team ^ 1) : unit->team);'
       sig     = { param($ctl, $run) (Count-UnitTeamDiff $ctl $run) -gt 0 }
       expectedKinds = @('u', 'ids')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'the team column of the u records moved for the same unit id' },

