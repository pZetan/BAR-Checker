# B1 / K08 (24 Sep 2026): past frame 300 the LuaUI handle's GameFrame(f) callins are not delivered inside the SimFrame
# but queued (every one, in order) and delivered from its DrawGenesis, right after that callin ran: simulation
# callbacks crossing the Lua draw boundary. Synced and unsynced gadget halves and LuaGaia are untouched. Gated at
# 300 (not the usual 600) because the record lives on gui2, which ends at 360; the 9q hold at 246 stays clear.
@{
name = 'B1-luaui-gameframe-delivered-inside-the-draw'
file = 'rts\Lua\LuaHandle.cpp'
target = 'spring'
expectedExit = 1
expectedKinds = @('k08', 'k17')   # record kinds this build must move, copied from the FAIL line's kinds: part
# MEASURED 24 Sep 2026: -Mode check -GuiExe spring-broken.exe (stock headless legs), runs-v3/20260924-2259xx-check against the b7fix pin: "gui2: FAIL - block 'chk_results_ui|#B EV 360' differs [2 differ, 0 missing, 0 extra of 63] kinds: chk_results_ui[u=60 k08=2 k17=2 UnitCmdDone=1]", OVERALL FAIL 120.2 s: 'k08 phases' gains in-draw, the k17 sets gain +1 offsets, the eight other legs PASS
cluster = 'B1 / K08: LuaUI GameFrame callins held and delivered inside the draw (after DrawGenesis), past frame 300'
collector = 'gui2''s ''k08 phases <set>'' line at each gui2 checkpoint (base {outside}); the ''k17 offsets'' sets move with it (Update sees frames not yet delivered)'
find = @('void CLuaHandle::GameFrame(int frameNum)
{
	RECOIL_DETAILED_TRACY_ZONE;
	if (killMe) {
',
'DRAW_CALLIN(DrawGenesis)
')
repl = @('static std::vector<int> chkHeldFrames;   // ONE FAULT (B1 / K08): LuaUI''s GameFrame callins held for the draw
static bool chkDeliveringHeld = false;
void CLuaHandle::GameFrame(int frameNum)
{
	RECOIL_DETAILED_TRACY_ZONE;
	if (!chkDeliveringHeld && !GetHandleSynced(L) && GetName() == "LuaUI" && gs->frameNum > 300) {
		chkHeldFrames.push_back(frameNum);
		return;
	}
	if (killMe) {
',
'void CLuaHandle::DrawGenesis()
{
	static const LuaHashString cmdStr("DrawGenesis");
	RunDrawCallIn(cmdStr);
	// ONE FAULT (B1 / K08): the held GameFrame callins land here, inside the draw, in order
	if (!GetHandleSynced(L) && GetName() == "LuaUI" && !chkHeldFrames.empty()) {
		std::vector<int> held;
		held.swap(chkHeldFrames);
		chkDeliveringHeld = true;
		for (const int f : held) GameFrame(f);
		chkDeliveringHeld = false;
	}
}
')
}
