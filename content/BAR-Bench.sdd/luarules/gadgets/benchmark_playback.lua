-- benchmark_playback.lua (our port) — snapshot-bench playback for SD-129 scenarios.
-- Pattern from github.com/bruno-dasilva/bar-benchmarks (lategame1), adapted:
--   * spawn by defName (immune to unitdef-ID drift), defID fallback
--   * ORIG capture frame read from data.snapshot.frame (not hardcoded)
--   * team resources restored from the snapshot
--   * command opts carried as raw coded numbers (exact GiveOrder round-trip)
--   * deterministic start: `/luarules bench_start` comes from debugcommands at a
--     fixed frame; with the incoming-link throttle disabled the snapshot is
--     always assembled by then, so the spawn frame is identical across runs
--   * exit handshake with the scenario driver widget (ScenarioBenchDriver=1):
--     synced sets GameRulesParam snapshotBenchState=2 at window end; the widget
--     flushes its [EngineProfileCSV] buffer and replies "sbdack" via
--     SendLuaRulesMsg; unsynced quits on ack (or a 15s wall fallback / no widget)
function gadget:GetInfo()
	return {
		name    = "Benchmark Playback",
		desc    = "Restores a captured snapshot and replays births/deaths/orders. Trigger: /luarules bench_start",
		author  = "",
		date    = "2026",
		license = "GPL v2 or later",
		layer   = 0,
		enabled = true,
	}
end

local SNAPSHOT_FILE   = "benchmark_snapshot.lua"
-- Playback window is DERIVED from the snapshot's event log (max event frame -
-- capture frame), so benchmark length is controlled by trimming the snapshot
-- file (trim-snapshot.mjs), never by editing this gadget. Fallback if the log
-- is empty: 5000.
local PLAYBACK_FALLBACK = 5000
local CHUNK_SIZE      = 32 * 1024
-- The bench_start chat command crosses the client->server->sim net path, so
-- the frame it is CONSUMED at can jitter by ±1-2 under different pacing
-- (observed: fightertest stop-toggle at w4 shifted its teardown by a frame).
-- The synced gadget therefore only ARMS on bench_start and starts sharp at
-- the next multiple of START_QUANTUM — bit-identical start frames by
-- construction as long as the command lands within the same quantum.
local START_QUANTUM   = 60

if gadgetHandler:IsSyncedCode() then

	local Game_maxUnits = Game.maxUnits
	local data
	local unitMap    = {}
	local featureMap = {}
	local state      = "waiting_chunks"
	local benchStartFrame = nil
	local chunks = {}
	local benchStartPending = false
	local origCaptureFrame = nil
	local playbackWindow = PLAYBACK_FALLBACK

	local function resolveUnitDefID(u)
		if u.defName and UnitDefNames[u.defName] then return UnitDefNames[u.defName].id end
		return u.defID
	end

	local function resolveFeatureDefID(f)
		if f.defName and FeatureDefNames[f.defName] then return FeatureDefNames[f.defName].id end
		return f.defID
	end

	local function isFactory(uDefID)
		local ud = UnitDefs[uDefID]
		return ud and ud.isFactory
	end

	local function isCommander(uDefID)
		local ud = UnitDefs[uDefID]
		if not ud then return false end
		if ud.customParams and ud.customParams.iscommander then return true end
		local n = ud.name or ""
		return n:sub(1,6) == "armcom" or n:sub(1,6) == "corcom" or n:sub(1,6) == "legcom"
	end

	local commanderCount = {}
	local commanderUnits = {}

	local function remapUnitParams(params)
		if not params then return params end
		local out = {}
		for i, v in ipairs(params) do out[i] = v end
		if #out >= 1 and #out < 3 then
			local target = out[1]
			if type(target) == "number" then
				if target >= Game_maxUnits then
					local mapped = featureMap[target - Game_maxUnits]
					if mapped then out[1] = mapped + Game_maxUnits
					else return nil end
				else
					local mapped = unitMap[target]
					if mapped then out[1] = mapped
					else return nil end
				end
			end
		end
		return out
	end

	local function spawnFeature(f)
		local defID = resolveFeatureDefID(f)
		if not defID then return end
		local newID = Spring.CreateFeature(defID, f.pos[1], f.pos[2], f.pos[3], f.heading or 0, f.team)
		if not newID then return end
		featureMap[f.origID] = newID
		if f.health and f.maxHealth and f.maxHealth > 0 then
			Spring.SetFeatureHealth(newID, f.health)
			Spring.SetFeatureMaxHealth(newID, f.maxHealth)
		end
		if f.resources then
			Spring.SetFeatureResources(newID, f.resources.metal or 0, f.resources.energy or 0)
		end
		if f.rotation then
			Spring.SetFeatureRotation(newID, f.rotation[1], f.rotation[2], f.rotation[3])
		end
	end

	local function spawnUnit(u)
		local defID = resolveUnitDefID(u)
		if not defID then return end
		local newID = Spring.CreateUnit(defID, u.pos[1], u.pos[2], u.pos[3], u.heading or 0, u.team, u.beingBuilt or false)
		if not newID then
			if isCommander(defID) then
				Spring.Echo(string.format("[SnapshotBench] SPAWN FAILED for commander: team=%d defName=%s origID=%d",
					u.team, tostring(u.defName), u.origID))
			end
			return
		end
		unitMap[u.origID] = newID
		if isCommander(defID) then
			commanderCount[u.team] = (commanderCount[u.team] or 0) + 1
			commanderUnits[newID] = true
		end
		if u.health and u.maxHealth then
			Spring.SetUnitHealth(newID, { health = u.health, build = u.buildProgress or 1, paralyze = u.paralyzeDmg or 0 })
			Spring.SetUnitMaxHealth(newID, u.maxHealth)
		end
		if u.experience and u.experience > 0 then Spring.SetUnitExperience(newID, u.experience) end
		if u.velocity then Spring.SetUnitVelocity(newID, u.velocity[1], u.velocity[2], u.velocity[3]) end
		if u.cloak then Spring.SetUnitCloak(newID, true) end
		if u.stockpile and u.stockpile.count and u.stockpile.count > 0 then
			Spring.SetUnitStockpile(newID, u.stockpile.count, u.stockpile.buildPct or 0)
		end
		if u.shields then
			for i, s in pairs(u.shields) do
				Spring.SetUnitShieldState(newID, i, s.enabled, s.power)
			end
		end
		if u.rulesParams then
			for k, v in pairs(u.rulesParams) do Spring.SetUnitRulesParam(newID, k, v) end
		end
		if u.commands and not isFactory(defID) then
			for _, cmd in ipairs(u.commands) do
				local mapped = remapUnitParams(cmd.params)
				if mapped then
					Spring.GiveOrderToUnit(newID, cmd.id, mapped, cmd.opts or 0)
				end
			end
		end
	end

	local function applyEventsFor(origFrame)
		local e = data.events[origFrame]
		if not e then return end
		if e.births then
			for _, b in ipairs(e.births) do
				local defID = resolveUnitDefID(b)
				if defID then
					local newID = Spring.CreateUnit(defID, b.pos[1], b.pos[2], b.pos[3], b.heading or 0, b.team, false)
					if newID then unitMap[b.origID] = newID end
				end
			end
		end
		if e.deaths then
			for _, d in ipairs(e.deaths) do
				local newID = unitMap[d.origID]
				if newID and Spring.ValidUnitID(newID) then
					Spring.DestroyUnit(newID, false, false)
				end
			end
		end
		if e.orders then
			for _, o in ipairs(e.orders) do
				local newID = unitMap[o.origID]
				if newID and Spring.ValidUnitID(newID) and not isFactory(Spring.GetUnitDefID(newID)) then
					local mapped = remapUnitParams(o.params)
					if mapped then
						Spring.GiveOrderToUnit(newID, o.cmdID, mapped, o.opts or 0)
					end
				end
			end
		end
	end

	local function validateEnv()
		local env = data.snapshot.env
		if not env then return true end
		if env.mapName and env.mapName ~= Game.mapName then
			Spring.Echo(string.format("[SnapshotBench] WARNING: snapshot map=%q but current map=%q",
				env.mapName, Game.mapName))
		end
		local haveTeams = {}
		for _, tID in ipairs(Spring.GetTeamList()) do haveTeams[tID] = true end
		local missing = {}
		for _, t in ipairs(env.teams or {}) do
			if not haveTeams[t.teamID] then missing[#missing + 1] = t.teamID end
		end
		if #missing > 0 then
			Spring.Echo("[SnapshotBench] ERROR: playback script is missing teams: " .. table.concat(missing, ","))
			return false
		end
		return true
	end

	local function restoreTeamResources()
		for _, t in ipairs(data.snapshot.env.teams or {}) do
			if t.metalStorage then
				Spring.SetTeamResource(t.teamID, "ms", t.metalStorage)
				Spring.SetTeamResource(t.teamID, "es", t.energyStorage or 0)
			end
			if t.metal then
				Spring.SetTeamResource(t.teamID, "m", t.metal)
				Spring.SetTeamResource(t.teamID, "e", t.energy or 0)
			end
		end
	end

	local scheduledStartFrame = nil

	local function armBenchmark()
		if state == "waiting_chunks" then
			Spring.Echo("[SnapshotBench] bench_start received before snapshot finished loading; deferring (NOTE: late assembly breaks fixed-frame determinism — raise the bench_start debugcommand frame)")
			benchStartPending = true
			return
		end
		if state ~= "ready" then
			Spring.Echo("[SnapshotBench] bench_start ignored; state=" .. state)
			return
		end
		local f = Spring.GetGameFrame()
		scheduledStartFrame = (math.floor(f / START_QUANTUM) + 1) * START_QUANTUM
		state = "armed"
		Spring.Echo(string.format("[SnapshotBench] armed at frame %d; starting sharp at frame %d",
			f, scheduledStartFrame))
	end

	local function startBenchmark()
		state = "running"
		benchStartFrame = Spring.GetGameFrame()
		origCaptureFrame = data.snapshot.frame

		-- spawn snapshot FIRST, clear pre-existing AFTER (team-death gadget
		-- would otherwise kill CreateUnit on commander-less teams; see source)
		local preUnits    = Spring.GetAllUnits()
		local preFeatures = Spring.GetAllFeatures()
		Spring.Echo(string.format("[SnapshotBench] Starting at frame %d (origFrame %d): spawning %d units, %d features (clearing %d pre-existing units, %d features after)",
			benchStartFrame, origCaptureFrame, #data.snapshot.units, #data.snapshot.features,
			#preUnits, #preFeatures))
		for _, feat in ipairs(data.snapshot.features) do spawnFeature(feat) end
		for _, u    in ipairs(data.snapshot.units)    do spawnUnit(u)      end
		for _, uID in ipairs(preUnits)    do Spring.DestroyUnit(uID, false, true) end
		for _, fID in ipairs(preFeatures) do Spring.DestroyFeature(fID)           end
		restoreTeamResources()

		local spawned = 0
		for _ in pairs(unitMap) do spawned = spawned + 1 end
		Spring.SetGameRulesParam("snapshotBenchState", 1)
		SendToUnsynced("benchmarkStart")
		Spring.Echo(string.format("[SnapshotBench] Spawn done: %d units mapped. Replaying %d frames.",
			spawned, playbackWindow))
	end

	local function cheapChecksum(s)
		local sum = 0
		for i = 1, #s do sum = (sum + s:byte(i)) % 4294967296 end
		return sum
	end

	local chunkIssues = 0
	local function reportChunkIssue(fmt, ...)
		chunkIssues = chunkIssues + 1
		if chunkIssues <= 8 then
			Spring.Echo("[SnapshotBench] " .. string.format(fmt, ...))
		elseif chunkIssues == 9 then
			Spring.Echo("[SnapshotBench] (further chunk-issue logs suppressed)")
		end
	end

	local function finalizeSnapshot(expectedCount, expectedTotalLen)
		local sumInRange, inRange = 0, 0
		for i = 0, expectedCount - 1 do
			local c = chunks[i]
			if c then inRange = inRange + 1; sumInRange = sumInRange + #c end
		end
		if inRange ~= expectedCount then
			Spring.Echo(string.format("[SnapshotBench] ERROR: %d/%d chunks arrived — snapshot incomplete",
				inRange, expectedCount))
			return
		end
		if expectedTotalLen and sumInRange ~= expectedTotalLen then
			Spring.Echo(string.format("[SnapshotBench] ERROR: chunk-sum mismatch: %d vs expected %d",
				sumInRange, expectedTotalLen))
			return
		end
		-- pair-wise concat (16MB luaL_Buffer pathology; see source gadget)
		local pieces = {}
		for i = 0, expectedCount - 1 do pieces[i + 1] = chunks[i] end
		chunks = nil
		while #pieces > 1 do
			local nxt = {}
			for i = 1, #pieces, 2 do
				if pieces[i + 1] then nxt[#nxt + 1] = pieces[i] .. pieces[i + 1]
				else nxt[#nxt + 1] = pieces[i] end
			end
			pieces = nxt
		end
		local content = pieces[1]
		if #content ~= sumInRange then
			Spring.Echo("[SnapshotBench] ERROR: pair-concat length mismatch")
			return
		end
		local loader, err = loadstring(content, "benchmark_snapshot")
		if not loader then
			Spring.Echo("[SnapshotBench] ERROR: loadstring failed: " .. tostring(err))
			return
		end
		data = loader()
		do
			local maxEv = nil
			for f in pairs(data.events) do
				if not maxEv or f > maxEv then maxEv = f end
			end
			if maxEv and maxEv > data.snapshot.frame then
				playbackWindow = maxEv - data.snapshot.frame
			end
		end
		Spring.Echo(string.format(
			"[SnapshotBench] Snapshot ready at frame %d: origFrame=%d, %d units, %d features, %d issue(s), playbackWindow=%d.",
			Spring.GetGameFrame(), data.snapshot.frame, #data.snapshot.units, #data.snapshot.features, chunkIssues, playbackWindow))
		if not validateEnv() then return end
		state = "ready"
		if benchStartPending then
			benchStartPending = false
			armBenchmark()
		end
	end

	local function splitColon(s, n)
		local out = {}
		local start = 1
		for _ = 1, n - 1 do
			local c = s:find(":", start, true)
			if not c then return nil end
			out[#out + 1] = s:sub(start, c - 1)
			start = c + 1
		end
		out[#out + 1] = s:sub(start)
		return out
	end

	function gadget:RecvLuaMsg(msg, playerID)
		if msg:sub(1,4) == "bsc:" then
			local parts = splitColon(msg:sub(5), 4)
			if not parts then reportChunkIssue("ERROR: malformed bsc header"); return end
			local idx    = tonumber(parts[1])
			local expLen = tonumber(parts[2])
			local expCk  = tonumber(parts[3])
			local body   = parts[4]
			if not idx or not expLen or not expCk or not body then
				reportChunkIssue("ERROR: malformed bsc numerics"); return
			end
			if #body ~= expLen then
				reportChunkIssue("ERROR: chunk %d length %d != expected %d", idx, #body, expLen); return
			end
			if cheapChecksum(body) ~= expCk then
				reportChunkIssue("ERROR: chunk %d checksum mismatch", idx); return
			end
			if chunks[idx] then return end -- first-write semantics
			chunks[idx] = body
			return
		end
		if msg:sub(1,4) == "bsd:" then
			local parts = splitColon(msg:sub(5), 2)
			if not parts then return end
			local count = tonumber(parts[1])
			local tlen  = tonumber(parts[2])
			if count then finalizeSnapshot(count, tlen) end
			return
		end
		if msg == "sbdack" then
			SendToUnsynced("benchmarkQuit")
			return
		end
	end

	function gadget:GotChatMsg(msg, playerID)
		if msg == "bench_start" then armBenchmark() end
	end

	function gadget:GameFrame(f)
		if state == "armed" then
			if f >= scheduledStartFrame then startBenchmark() end
			return
		end
		if state ~= "running" then return end
		local rel = f - benchStartFrame
		if rel < 1 then return end
		applyEventsFor(origCaptureFrame + rel)
		if rel >= playbackWindow then
			state = "done"
			Spring.SetGameRulesParam("snapshotBenchState", 2)
			Spring.Echo(string.format("[SnapshotBench] Replay window done: %d sim frames.", playbackWindow))
			SendToUnsynced("benchmarkPlaybackDone", playbackWindow)
		end
	end

else
	-- UNSYNCED half: stream snapshot file to synced; wall timing; results; quit.

	local function cheapChecksum(s)
		local sum = 0
		for i = 1, #s do sum = (sum + s:byte(i)) % 4294967296 end
		return sum
	end

	local timingActive = false
	local simFrameTimes = {}
	local lastSimTimerUS
	local lastFrameType = 'draw'

	local function diffMs(now, prev)
		return Spring.DiffTimers(now, prev, true, true)
	end

	function gadget:Update()
		if not timingActive then return end
		local now = Spring.GetTimerMicros()
		if lastFrameType == 'sim' then
			simFrameTimes[#simFrameTimes + 1] = diffMs(now, lastSimTimerUS)
			lastFrameType = 'update'
		end
	end

	function gadget:GameFrame(n)
		if not timingActive then return end
		local now = Spring.GetTimerMicros()
		if lastFrameType == 'sim' then
			simFrameTimes[#simFrameTimes + 1] = diffMs(now, lastSimTimerUS)
		end
		lastSimTimerUS = now
		lastFrameType = 'sim'
	end

	function gadget:DrawGenesis()
		if not timingActive then return end
		lastFrameType = 'draw'
	end

	local Json = Json or VFS.Include('common/luaUtilities/json.lua')
	local quitArmed = false
	local quitDeadline = nil

	function gadget:Initialize()
		Spring.Echo("[SnapshotBench] (unsynced) opening " .. SNAPSHOT_FILE)
		local fh = io.open(SNAPSHOT_FILE, "rb")
		if not fh then
			Spring.Echo("[SnapshotBench] (unsynced) ERROR: cannot open " .. SNAPSHOT_FILE)
			return
		end
		local numChunks = 0
		local totalLen  = 0
		while true do
			local chunk = fh:read(CHUNK_SIZE)
			if not chunk or #chunk == 0 then break end
			Spring.SendLuaRulesMsg(string.format("bsc:%d:%d:%d:%s",
				numChunks, #chunk, cheapChecksum(chunk), chunk))
			numChunks = numChunks + 1
			totalLen  = totalLen + #chunk
		end
		fh:close()
		Spring.SendLuaRulesMsg(string.format("bsd:%d:%d", numChunks, totalLen))
		Spring.Echo(string.format("[SnapshotBench] (unsynced) queued %d chunks (%d bytes)", numChunks, totalLen))

		local startTimer
		gadgetHandler:AddSyncAction("benchmarkStart", function()
			startTimer = Spring.GetTimer()
			simFrameTimes = {}
			lastSimTimerUS = nil
			lastFrameType = 'draw'
			timingActive = true
		end)
		gadgetHandler:AddSyncAction("benchmarkQuit", function()
			Spring.Echo("[SnapshotBench] widget ack received; exiting")
			Spring.SendCommands("quitforce")
		end)
		gadgetHandler:AddSyncAction("benchmarkPlaybackDone", function(_, simFrames)
			timingActive = false
			local wall = startTimer and Spring.DiffTimers(Spring.GetTimer(), startTimer) or 0
			Spring.Echo(string.format(
				"[SnapshotBench] DONE. %d sim frames in %.3fs wall = %.1f frames/s.",
				simFrames, wall, wall > 0 and (simFrames / wall) or 0))
			local sorted = {}
			for i, v in ipairs(simFrameTimes) do sorted[i] = v end
			table.sort(sorted)
			local total = 0
			for _, v in ipairs(sorted) do total = total + v end
			local n = #sorted
			local report = {
				timestamp    = os.date("%Y-%m-%d %H:%M:%S"),
				map          = tostring(Game.mapName),
				game_name    = tostring(Game.gameName),
				engine       = tostring(Engine.versionFull),
				sim_frames   = simFrames,
				wall_s       = wall,
				fps          = wall > 0 and (simFrames / wall) or 0,
				sim_mean_ms  = n > 0 and (total / n) or 0,
				sim_p50_ms   = n > 0 and sorted[math.max(1, math.floor(0.50 * n))] or 0,
				sim_p95_ms   = n > 0 and sorted[math.max(1, math.floor(0.95 * n))] or 0,
				sim_p99_ms   = n > 0 and sorted[math.max(1, math.floor(0.99 * n))] or 0,
				sim_n        = n,
			}
			local out = io.open("benchmark-results.json", "wb")
			if out then
				out:write(Json.encode(report))
				out:write("\n")
				out:close()
				Spring.Echo("[SnapshotBench] wrote benchmark-results.json")
			end
			if Spring.GetConfigInt("ScenarioBenchDriver", 0) == 0 then
				Spring.SendCommands("quitforce")
			else
				-- wait for the driver widget's flush ack, wall-clock fallback 15s
				quitArmed = true
				quitDeadline = Spring.GetTimer()
			end
		end)
	end

	local function quitFallback()
		if quitArmed and quitDeadline and Spring.DiffTimers(Spring.GetTimer(), quitDeadline) > 15 then
			Spring.Echo("[SnapshotBench] no widget ack after 15s; exiting anyway")
			Spring.SendCommands("quitforce")
			quitArmed = false
		end
	end

	local baseUpdate = gadget.Update
	function gadget:Update()
		baseUpdate(self)
		quitFallback()
	end
end
