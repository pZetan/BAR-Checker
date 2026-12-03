-- Snapshot-bench mutator override: DISABLED for benchmark determinism.
-- This gadget's unsynced half sends LuaRulesMsg telemetry on wall-clock timers;
-- consumption frames jitter between runs at speed 20 and leak nondeterminism
-- into the synced sim (see SNAPSHOT-BENCH-FINDINGS.md, battery r2 MsgLog diff).
-- Telemetry/display only - benchmark scenarios lose nothing. Mutator-only:
-- normal games and replays are untouched.
function gadget:GetInfo()
	return {
		name    = "game_frametime_broadcast (snapshot-bench stub)",
		desc    = "Disabled for benchmark determinism (wall-clock LuaRulesMsg sender)",
		author  = "",
		date    = "2026",
		license = "GNU GPL, v2 or later",
		layer   = 0,
		enabled = false,
	}
end
