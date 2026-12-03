    @{ name    = 'K2-suppress-recvluamsg'
       cluster = 'K2 - LuaMsg deliveries do not reach the handles'
       collector = 'EVPERLEG RecvLuaMsg (20 records in the baseline, frame-stamped)'
       file    = 'rts\Lua\LuaHandle.cpp'
       # CONTROL MEASURED FIRST: exactly 20 RecvLuaMsg lines in the baseline L stream.
       # ANCHOR CHOSEN, NOT TAKEN: the obvious line in this function,
       # 'lua_pushnumber(L, playerID);', occurs SEVEN times in the file and GATE 7
       # would reject it. The lua_pushsstring line carries a comment that makes it
       # unique.
       # Returning before RunCallIn means the callin never fires and the record is
       # never written. The guard sits mid-way through the f=600-620 window the row
       # names, so the count FALLS rather than going to zero - a count comparison
       # rather than a presence test.
       find    = "	lua_pushsstring(L, msg); // allows embedded 0's"
       repl    = "	if (gs->frameNum > 610) return false;" + [char]10 + "	lua_pushsstring(L, msg); // allows embedded 0's"
       # SIGNATURE CORRECTED AFTER A DETECTED-UNATTRIBUTED RUN. The injection worked
       # perfectly - MEASURED in run 20260830-103349-quick, RecvLuaMsg went 20 -> 0 while
       # every other run on that day reads exactly 20. The signature was what failed: it
       # demanded the count "did not vanish" (-gt 0), on an assumption that the guard at
       # f>610 would catch only part of the f=600-620 window. It caught all of it, because
       # delivery is net-latent and every one of the 20 lands after 610.
       # A signature that reads the wrong thing while the injection reads right is the
       # fifth of its kind in this project. The control is exactly 20 in every run, so
       # "fell" is specific enough on its own.
       sig     = { param($ctl, $run)
                   ((Count-Ev $ctl 'RecvLuaMsg') -eq 20) -and
                   ((Count-Ev $run 'RecvLuaMsg') -lt (Count-Ev $ctl 'RecvLuaMsg')) }
       expectedKinds = @('RecvLuaMsg')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'RecvLuaMsg delivery count fell from the control 20 - LuaMsg deliveries were dropped' },

