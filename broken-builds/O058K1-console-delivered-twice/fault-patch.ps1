    @{ name    = 'O058K1-console-delivered-twice'
       cluster = 'O058 / K1 - a chat/console line is handled TWICE'
       collector = 'EVPERLEG: the Console record (the oracle keeps its own chkora: marker)'
       file    = 'rts\Lua\LuaHandle.cpp'
       # Doubles the AddConsoleLine callin for EVERY console line - the generic defect,
       # not one aimed at the marker we happen to record. Our marker doubles as a
       # consequence, which is the point: the collector sees a real duplicate delivery.
       find    = '	return RunCallIn(L, cmdStr, 2, 0);'
       repl    = '	{ RunCallIn(L, cmdStr, 2, 0); if (!cmdStr.GetGlobalFunc(L)) return true; lua_pushsstring(L, msg); lua_pushnumber(L, level); return RunCallIn(L, cmdStr, 2, 0); }'
       sig     = { param($ctl, $run)
                   (Count-Ev $run 'Console') -gt (Count-Ev $ctl 'Console') }
       expectedKinds = @('Console')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'the Console record count rose - the line was delivered twice' },

