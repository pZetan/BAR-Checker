# Review row 29 (K15, the minimap's large start-unit icons; the operator's rulings 34, 35, 43 and 49, 1-2 Oct 2026): BAR's
# 'Start Boxes' widget (luaui/Widgets/map_startbox.lua) draws each start unit as a large icon on the minimap before the
# game starts (buildIconList: iconSize = max(sx, sz) * 0.06) and removes itself once the game frame it reads passes 1
# (widget:Update and widget:DrawInMiniMap: 'if gameFrame > 1 then widgetHandler:RemoveWidget()', gameFrame from
# Spring.GetGameFrame); the normal icons then take over. The bug: icons that never shrink back - the widget outliving the
# start. Its only input is the frame LuaUI reads. THIS BUILD holds that read: Spring.GetGameFrame answers 1 to the LuaUI
# handle for sim frames 2-40 (LuaSyncedRead::GetGameFrame, the shared callout, only when the calling handle is LuaUI and
# unsynced - the synced handles and LuaRules' unsynced half read as before), the way a UI-side copy of the frame counter
# refreshed late would: the widget keeps drawing its icons over the game's first 40 frames. The checker's player leg gui3
# runs under StartPosType 2 (the only start type the widget loads for) and records the widget handler's state for it at
# frame 1 and in the second Update pass after frame 2's GameFrame callin ('startbox <at 1> <after the start>' in gui3's
# '#B GUIPERLEG startbox': 'true false' on the base, 'true true' here). Every other LuaUI read
# of the frame in 2-40 is held too (the checker widget's own frame stamps of those frames on the rendered legs move with
# it, e.g. gui3's 'draw' lines); the record of the idea is the 'startbox' line.
@{
name = 'K15-luaui-frame-read-stale-at-start'
target = 'spring'
expectedExit = 1
expectedKinds = @('startbox')   # MEASURED 2 Oct 2026: (filled from the proof run)
cluster = 'Review row 29: the minimap''s large start-unit icons outliving the start (the LuaUI frame read held at the first frame)'
collector = "gui3's 'startbox <active at frame 1> <active after the start>' line ('#B GUIPERLEG startbox', chk3_oracle_ui.lua widget:GameFrame / widget:Update): BAR's Start Boxes widget's state"
requiredLeg = 'gui3'
needsFullMatrix = $true
changes = @(
  @{ file = 'rts\Lua\LuaSyncedRead.cpp';
     find = @('int LuaSyncedRead::GetGameFrame(lua_State* L)
{
	const int simFrames = gs->GetLuaSimFrame();
');
     repl = @('int LuaSyncedRead::GetGameFrame(lua_State* L)
{
	// ONE FAULT (review row 29 / K15, 2 Oct 2026): the LuaUI handle''s frame read held at the first frame for sim frames
	// 2-40 (a UI-side copy of the counter refreshed late); every other handle reads the live counter
	int simFrames = gs->GetLuaSimFrame();
	if (!CLuaHandle::GetHandleSynced(L) && CLuaHandle::GetHandle(L) != nullptr && CLuaHandle::GetHandle(L)->GetName() == "LuaUI" && simFrames >= 2 && simFrames <= 40)
		simFrames = 1;
') }
)
}
