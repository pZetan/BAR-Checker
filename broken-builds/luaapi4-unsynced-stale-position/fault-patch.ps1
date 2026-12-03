    @{ name    = 'luaapi4-unsynced-stale-position'
       cluster = 'lua-api#4 (of the 18) - unsynced getters return boundary-captured values'
       collector = 'UNSYNC vs SYNC: the U projection differs while S is untouched'
       file    = 'rts\Lua\LuaSyncedRead.cpp'
       find    = '	return (GetSolidObjectPosition(L, ParseUnit(L, __func__, 1), false));'
       repl    = '	if (gs->frameNum > 600 && !CLuaHandle::GetHandleSynced(L)) {' + [char]10 + '		const CUnit* su_ = ParseUnit(L, __func__, 1);' + [char]10 + '		if (su_ != nullptr) { lua_pushnumber(L, su_->pos.x + 0.5f); lua_pushnumber(L, su_->pos.y); lua_pushnumber(L, su_->pos.z); return 3; }' + [char]10 + '	}' + [char]10 + '	return (GetSolidObjectPosition(L, ParseUnit(L, __func__, 1), false));'
       sig     = { param($ctl, $run) ((Count-StreamDiff $ctl $run '#B U ') -gt 0) -and ((Count-StreamDiff $ctl $run '#B S ') -eq 0) }
       expectedKinds = @('u')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'U differs while S is bit-identical - the UNSYNC/SYNC split itself' },

