# B28 (24 Sep 2026): the base stores every save request (CGame::Save) and writes the file at the main loop's next top
# whether the game is paused or not. This build drops the request while the game is paused: the held-frame save of
# gui2's 'grown' hold never appears (the f=4260 save on the other legs is taken unpaused and is unaffected).
@{
name = 'B28-save-request-dropped-while-paused'
file = 'rts\Game\Game.cpp'
target = 'spring'
expectedExit = 1
expectedKinds = @('holdsave', 'entry')   # record kinds this build must move, copied from the FAIL line's kinds: part
# MEASURED 24 Sep 2026: -Mode check -GuiExe spring-broken.exe (stock headless legs), runs-v3/20260924-2307xx-check against the b7fix
# pin: "gui2: FAIL - block 'chk_results_ui|#B EV 240' differs [2 differ, 0 missing, 0 extra of 63; by stream: chk_results_ui=1
# footprint=1] kinds: chk_results_ui[holdsave=2] footprint[entry=2]", OVERALL FAIL 110.8 s: 'holdsave exists=false' and no
# 'entry Saves/chkhold.ssf' line; the f=4260 saves of the other legs (taken unpaused) are untouched.
cluster = 'B28: a savegame requested while the game is paused (from a held frame''s Update) is dropped'
collector = 'gui2''s ''holdsave exists=<bool>'' line in the f=240 EV block (base true) and the ''entry Saves/chkhold.ssf'' line of its footprint block'
find = @('void CGame::Save(std::string&& fileName, std::string&& saveArgs)
{
	RECOIL_DETAILED_TRACY_ZONE;
	globalSaveFileData.name = std::move(fileName);
')
repl = @('void CGame::Save(std::string&& fileName, std::string&& saveArgs)
{
	RECOIL_DETAILED_TRACY_ZONE;
	// ONE FAULT (B28, 24 Sep 2026): a save requested while the game is paused is dropped
	if (gs->paused)
		return;
	globalSaveFileData.name = std::move(fileName);
')
}
