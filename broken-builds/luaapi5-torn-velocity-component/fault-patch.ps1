    @{ name    = 'luaapi5-torn-velocity-component'
       cluster = 'lua-api#5 (of the 18) - multi-component getters tear on unjoined worker state'
       collector = 'UNSYNC vs SYNC: one torn component in the U projection'
       file    = 'rts\Lua\LuaSyncedRead.cpp'
       find    = '	return (GetWorldObjectVelocity(L, ParseInLosUnit(L, __func__, 1)));'
       repl    = '	if (gs->frameNum > 600 && !CLuaHandle::GetHandleSynced(L)) {' + [char]10 + '		const CUnit* sv_ = ParseInLosUnit(L, __func__, 1);' + [char]10 + '		if (sv_ != nullptr) { lua_pushnumber(L, sv_->speed.x); lua_pushnumber(L, sv_->speed.y + 0.25f); lua_pushnumber(L, sv_->speed.z); lua_pushnumber(L, sv_->speed.w); return 4; }' + [char]10 + '	}' + [char]10 + '	return (GetWorldObjectVelocity(L, ParseInLosUnit(L, __func__, 1)));'
       sig     = { param($ctl, $run) ((Count-StreamDiff $ctl $run '#B U ') -gt 0) -and ((Count-StreamDiff $ctl $run '#B S ') -eq 0) }
       expectedKinds = @('u')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'one torn component: U differs, S bit-identical' },

