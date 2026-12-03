    @{ name    = 'simmisc3-unsynced-quad-walk'
       cluster = 'sim-misc#3 (of the 18) - quadfield queries run concurrently with the sim batch'
       collector = 'UNSYNC vs SYNC: the unsynced spatial walk cannot equal the synced view'
       file    = 'rts\Lua\LuaSyncedRead.cpp'
       # Shrinks the rectangle for UNSYNCED callers only, so the id set differs without
       # mutating any shared container - the finding's chain is 'the id set, positions and
       # count go straight into the hash'.
       find    = '	quadField.GetProjectilesExact(qfQuery, mins, maxs);'
       # FIRST ATTEMPT MISSED: the checker queries the WHOLE MAP
       # (GetProjectilesInRectangle(0, 0, mapSizeX, mapSizeZ)), so nudging mins by 8 elmos
       # excluded an empty border strip and the two sets came back identical. Using the
       # RADIUS overload around map centre returns a genuinely different set.
       repl    = '	if (gs->frameNum > 600 && !CLuaHandle::GetHandleSynced(L))' + [char]10 + '		quadField.GetProjectilesExact(qfQuery, float3((xmin + xmax) * 0.5f, 0.0f, (zmin + zmax) * 0.5f), 1000.0f);' + [char]10 + '	else' + [char]10 + '		quadField.GetProjectilesExact(qfQuery, mins, maxs);'
       # MEASURED, and it changed what this injection proves. The unsynced walk perturbs
       # the SYNCED stream too (S diff 98,577 / U diff 98,585), because the quadfield query
       # touches scratch the running sim batch also uses. That is not a failed signature -
       # it IS sim-misc#3's claim, 'main executes quadfield queries concurrently with the
       # running sim batch'. It is also what separates this from lua-api#4/#5, which are
       # pure read-path defects and leave S bit-identical.
       sig     = { param($ctl, $run) ((Count-StreamDiff $ctl $run '#B U ') -gt 0) -and ((Count-StreamDiff $ctl $run '#B S ') -gt 0) }
       expectedKinds = @('p', 'q')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'BOTH views move - the unsynced walk and the sim batch interfere (S and U)' },

