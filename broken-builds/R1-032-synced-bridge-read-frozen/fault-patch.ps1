    @{ name    = 'R1-032-synced-bridge-read-frozen'
       cluster = 'R1-032 Staleness of synced values read by unsynced gadget halves - the frozen-cache half: past f=600 the SYNCED proxy table serves every string-keyed read from a per-key cache filled at the first read, so the unsynced half sees the value the sim published at that first read for the rest of the game'
       collector = 'the ''#B SYNCB <f>'' record: the synced half publishes _G.chkora = {f = frame, [1] = frame, s = tostring(frame)} every frame and the unsynced half reads SYNCED.chkora at every SYNCB checkpoint, writing ''syncb read=<frame> pub_f=<f> pub_1=<[1]> pub_s=<s>'' (the lag is the wrapper''s to compute from the two raw columns), compared per-leg against the embedded baseline'
       file    = 'rts\Lua\LuaSyncedTable.cpp'
       # SyncTableIndex (LuaSyncedTable.cpp:18) is the SYNCED proxy's __index: it copies the key into the
       # synced state, rawgets the global and copies the value back (LuaUtils::CopyData both ways) on every
       # read. Past f=600, for a string key, the build first looks up registry['chkfrozen_<key>'] in the
       # reading (unsynced) state and returns it if present; otherwise it performs the same copy once,
       # stores the copy under that registry key and returns it - the value is frozen at the first read
       # after the guard opens. GlobalSynced.h is included ahead of the function for gs.
       find    = 'static int SyncTableIndex(lua_State* dstL)' + [char]10 + '{' + [char]10 + '	if (lua_isnoneornil(dstL, -1))' + [char]10 + '		return 0;'
       repl    = '#include "Sim/Misc/GlobalSynced.h"' + [char]10 + 'static int SyncTableIndex(lua_State* dstL)' + [char]10 + '{' + [char]10 + '	if (lua_isnoneornil(dstL, -1))' + [char]10 + '		return 0;' + [char]10 + '	if (gs->frameNum > 600 && lua_type(dstL, 2) == LUA_TSTRING) { lua_pushfstring(dstL, "chkfrozen_%s", lua_tostring(dstL, 2)); lua_pushvalue(dstL, -1); lua_rawget(dstL, LUA_REGISTRYINDEX); if (!lua_isnil(dstL, -1)) { lua_remove(dstL, -2); return 1; } lua_pop(dstL, 1); auto chkslh = CSplitLuaHandle::GetSyncedHandle(dstL); if (chkslh->IsValid()) { auto chksrc = chkslh->GetLuaState(); const int chktop = lua_gettop(chksrc); lua_pushvalue(chksrc, LUA_GLOBALSINDEX); lua_pushvalue(dstL, 2); LuaUtils::CopyData(chksrc, dstL, 1); lua_pop(dstL, 1); lua_rawget(chksrc, -2); LuaUtils::CopyData(dstL, chksrc, 1); lua_settop(chksrc, chktop); lua_pushvalue(dstL, -2); lua_pushvalue(dstL, -2); lua_rawset(dstL, LUA_REGISTRYINDEX); lua_remove(dstL, -2); return 1; } lua_pop(dstL, 1); }'
       # MEASURED 6 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260906-005131-quick
       # vs control runs-v3/20260906-004424-check (the restored a437ae7b content, before the f=12960 R1-012 phases were added; the build was re-judged as declared in the 6 Sep 2026 01:44 sweep on the final content): the first SYNCB read after the guard is at f=720 and
       # freezes the copy; from '#B SYNCB 960' on the record reads 'syncb read=960 pub_f=720 pub_1=720
       # pub_s=720' against the control's 'syncb read=960 pub_f=960 pub_1=960 pub_s=960', through 'syncb
       # read=1200 pub_f=720 ...'; exactly the 52 SYNCB blocks differ, every other block identical (843
       # synced, 779 UI); wrapper "QUICK (incomplete): FAIL - block 'chk_results|#B SYNCB 960' differs [52
       # differ, 0 missing, 0 extra of 1654; by stream: chk_results=52] kinds: chk_results[syncb=104]",
       # exit 1. (First measured 5 Sep 2026, runs-v3/20260905-234625-quick, identical outcome.)
       expectedKinds = @('syncb')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'SYNCED reads frozen at the first read past f=600: pub_f stays 720 while read advances, from SYNCB 960, and nothing else moves' },
