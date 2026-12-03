    @{ name    = 'W8-gameover-transition-late'
       cluster = 'game-pipeline#0 - the game-over transition is observed on a different frame than it happens'
       collector = 'S stream w record, IsGameOver column - the transition frame is visible in it'
       file    = 'rts\Lua\LuaSyncedRead.cpp'
       # game-pipeline#0 is about the TRANSITION: the last KillTeam lands at f=1250
       # and game-over actually fires later, and post-game-over checkpoints exist at
       # all only because of the fix. The baseline shows the w record's IsGameOver
       # column flipping 0 -> 1 at '#B S 1140'. This injection holds the reported
       # value false until f=1500, so the transition is observed late while the
       # engine's own game-over is untouched - the sim still ends when it ends.
       find    = 'int LuaSyncedRead::IsGameOver(lua_State* L)
{
	if (game == nullptr)
		return 0;

	lua_pushboolean(L, game->IsGameOver());'
       repl    = 'int LuaSyncedRead::IsGameOver(lua_State* L)
{
	if (game == nullptr)
		return 0;

	lua_pushboolean(L, game->IsGameOver() && gs->frameNum > 1500);'
       sig     = { param($ctl, $run)
                   $a = Get-GameOverTransition $ctl
                   $b = Get-GameOverTransition $run
                   (($a -ne '') -or ($b -ne '')) -and ($a -ne $b) }
       expectedKinds = @('w')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'the IsGameOver column flips on a different checkpoint' },

