    @{ name    = 'W7-quadfield-walk-drops-a-unit'
       cluster = 'sim-move-path#0 / sim-misc#1 - a quadfield walk silently omits units it should return'
       collector = 'U stream q record: the five spatial queries are themselves the recorded surface'
       file    = 'rts\Sim\Misc\QuadField.cpp'
       # W7 is about torn walks of the quadfield under threading. Rather than try to race
       # it - which would give a probabilistic case in a gate that must be deterministic -
       # this drops a fixed, id-selected slice from the spherical walk after f=600. The
       # OUTCOME is what a torn walk produces: a query that returns fewer units than the
       # field holds. The five counts in the q record are exactly that surface.
       # PATCHED THE WRONG OVERLOAD FIRST, and it scored MISSED with 1655/1655 identical.
       # CQuadField::GetUnitsExact has two: (pos, radius, spherical) at :634 and
       # (mins, maxs) at :667. Every Lua spatial query - including GetUnitsInSphere,
       # which reads as though it wants the spherical one - goes through the RECTANGLE
       # overload (LuaSyncedRead.cpp: quadField.GetUnitsExact(qfQuery, mins, maxs)).
       # The injection was in code the query never executes. Fourth null of this session
       # and the same lesson each time: verify the CALL PATH, not the function name.
       find    = '			if (pos.z < mins.z || pos.z > maxs.z)
				continue;

			qfq.units->push_back(unit);'
       repl    = '			if (pos.z < mins.z || pos.z > maxs.z)
				continue;

			if (!(gs->frameNum > 600 && (unit->id % 101) == 0)) qfq.units->push_back(unit);'
       sig     = { param($ctl, $run)
                   (Count-QuadDiff $ctl $run) -gt 0 }
       expectedKinds = @('q')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'the spatial-query counts fell - a quadfield walk returned fewer units' },

