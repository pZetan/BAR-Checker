-- Snapshot-bench mutator override: DISABLE the Take Manager (AFK/idle handling).
-- Its unsynced half fires SendLuaRulesMsg on a WALL-CLOCK timer; the synced half
-- consumes it at a wall-dependent frame and mutates team/take state. In an
-- unattended benchmark at speed 20 this lands at a different frame every run —
-- the sole nondeterminism source found by the A/B battery (first divergent
-- frames +13..+49 after bench start, variable). Scenario runs have one nominal
-- human player who is intentionally idle; take/AFK semantics are meaningless
-- here. This override exists ONLY in the BAR-Bench.sdd mutator — normal games
-- and replays are untouched.
function gadget:GetInfo()
	return {
		name    = "Take Manager (snapshot-bench stub)",
		desc    = "Disabled for benchmark determinism (wall-clock AFK messages)",
		author  = "",
		date    = "2026",
		license = "WTFPL",
		layer   = 0,
		enabled = false,
	}
end
