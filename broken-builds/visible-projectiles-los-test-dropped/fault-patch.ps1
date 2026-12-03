# Review row 55 (1 Oct 2026; the operator's ruling 27): GetVisibleProjectiles in the per-frame draw-context calls (B9,
# the C2-UNWRAPPED walkers). The walker (LuaUnsyncedRead.cpp GetVisibleProjectiles) keeps, of the synced projectiles in
# the visible quads, those in the asked allyteam's LOS (losHandler->InLos(p, allyTeamID)) and in the camera's view. The
# checker's record: at gui2's c2icons hold the three projectiles it holds still in the air 2550 elmos from team 3's radar
# tower (sight 680) are asked for allyteam 3 (the base: none listed) and with -1 (all three): 'vproj c2icons <id>:<los>,<all>'
# in the '#B HELDPERLEG c2icons' block. THIS BUILD, past frame 300, drops the walker's LOS test: the three are listed for
# allyteam 3 too ('<id>:1,1'). The walker's crash case (K21-projectile-cache-keyed-only-by-frame) stays the exit-code arm.
@{
name = 'visible-projectiles-los-test-dropped'
file = 'rts\Lua\LuaUnsyncedRead.cpp'
target = 'spring'
expectedExit = 1
expectedKinds = @('vproj')   # MEASURED: to fill from the proof run
cluster = 'The visible-projectiles walker lists projectiles outside the asked allyteam''s LOS'
collector = "gui2's 'vproj c2icons ...' held-read line (base: <id>:0,1 for each of the three)"
find = @('			if (allyTeamID >= 0 && !losHandler->InLos(p, allyTeamID))
				continue;
')
repl = @('			// ONE FAULT (review row 55, 1 Oct 2026): past frame 300 the LOS test of the visible-projectiles walker is dropped
			if (allyTeamID >= 0 && gs->frameNum <= 300 && !losHandler->InLos(p, allyTeamID))
				continue;
')
}
