# Corrected W6 fault (1 Sep 2026)

The two old attempts were behaviorally inert - LuaUI registers its callins through TWO
mutually redundant paths and each attempt killed only one:
- Path A (Lua-driven):  widgets.lua UpdateCallIn -> LuaHandle.cpp:717 InsertEvent (during LoadCode)
- Path B (engine-driven): LuaUI.cpp:163 AddClient -> WantsEvent -> EventHandler.cpp:76 InsertEvent
ListInsert dedupes, so killing one path changes nothing. Dispatch never uses the handles[]
list AddClient maintains; per-event lists are everything.

The corrected fault guards the single choke point BOTH paths funnel through:

file: rts\Lua\LuaUI.cpp  (unique anchor; gs in scope - LuaUI.cpp:33 includes GlobalSynced.h)
find: 	return CLuaHandle::HasCallIn(L, name);
repl: 	return (gs->frameNum > 1300) ? false : CLuaHandle::HasCallIn(L, name);

Initial load runs at frameNum <= 0 (untouched); the f=1400 /luaui reload constructs the
new CLuaUI with frameNum = 1400, HasCallIn answers false for everything, so neither path
registers a single callin: the reloaded UI is deaf.

spring-broken-headless-ineffective-attempt2.exe is the old cached build (bincache key
859451DB385AB34864FD509ED3B01DE1) kept as the record of the two byte-identical misses.
