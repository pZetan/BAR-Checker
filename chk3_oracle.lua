function gadget:GetInfo()
	return {
		name    = 'BAR-Checker v3 Oracle',
		desc    = 'Pinned test script: drives the fault-trigger catalog and RECORDS raw outcomes. Staged by the wrapper (hash-verified before/after, deleted on exit).',
		author  = 'BAR-Checker',
		date    = '2026-08-27',
		license = 'GPL v2',
		layer   = 9999,
		enabled = true,
	}
end

-- ============================================================================
-- BAR-Checker v3 oracle.  See PLAN.md.
--
-- RULE R1 - NO DERIVED VALUES IN THE RUN.  This file formats and writes values it
-- read.  It computes no hash, no checksum, no accumulator and NO COUNT.  The
-- wrapper digests and counts.  (v2 hashed in-run; Spring's Lua is float-typed
-- -- luaconf.h:513 -- so that hash lost its low bits and 44 checkpoints collapsed
-- to 32 distinct values.  Removing the arithmetic removes the defect class.)
--
-- RULE R2 - UNIFORM PROJECTIONS ONLY.  Every field is a property of an object
-- class, recorded for all members.  No field exists because one finding needs it.
--
-- DESIGN LAW - every sim-AFFECTING action lives in the SYNCED half (frame-exact).
-- The UNSYNCED half is sim-neutral: selection, groups, pause, speed, chat, file
-- writes.  Synced Lua cannot do file I/O, so the synced projection is shipped to
-- the unsynced half in chunks and written there.
-- ============================================================================

local CHECK_EVERY = 60
local DEEP_EVERY  = 240
-- R1-023 (7 Sep 2026): the modoption chk_second marks the in-process SECOND game the unsynced
-- half starts with Spring.Reload when the first game ends; that game runs 760 frames (660 until 18 Sep 2026: its
-- net record was cut at the leg's 4700, so its tail was decided by the shutdown; now the wrapper cuts it at 660,
-- 100 frames below the quit as on every leg, and the 100 extra frames keep every record the 660 held) (its
-- checkpoints repeat the first game's block names, which the wrapper digests as '... ##2').
local MODOPTS     = Spring.GetModOptions() or {}
local SECOND_GAME = (tostring(MODOPTS.chk_second) == '1')
local END_FRAME   = SECOND_GAME and 760 or 4800   -- 4800 (5279/5280 for a few hours on 18 Sep 2026 while idea 2 had a paused window here)
local GUI2        = (tostring(MODOPTS.chk_gui2) == '1')   -- items 3/4/5 (16 Sep 2026): the traced gui2 leg's game (its start script sets chk_gui2)
local PL          = (tostring(MODOPTS.chk_pl) == '1')     -- pl (25 Sep 2026): the player leg's game (its start script sets chk_pl)
local PACE        = (tostring(MODOPTS.chk_pace) == '1')   -- the 60% leg's game (30 Sep 2026; gui4's chk_rt until then): the bench load, no phase of the checker's
-- 24 Sep 2026: on gui2 the checkpoints come every 120 frames (120, 240, 360), not 60. The 9q hold is sent at f=246
-- with no dip, and after a suspension its landing can reach about 306: the local server's 30-frame lead plus the
-- frames a resumed client simulates in one burst before it flushes the pause (59 measured on hc, 18 Sep 2026). With
-- a checkpoint at 300, the records taken there (the pair's positions, the speed and paused flag in the widget's gs
-- line) keyed on that landing; with the next checkpoint at 360 no record sits between the send and the worst-case
-- landing. The two other holds sit behind speed-0.1 dips whose worst landings stay under 120 and 180.
if GUI2 then CHECK_EVERY = 120 end
if PL then CHECK_EVERY = 120 end   -- pl (25 Sep 2026): 360 frames at speed 1, checkpoints at 120-multiples as gui2
-- gui2 populations (operator, 17 Sep 2026): the game's minimap widget scales every dot by 1 - 0.5 x units/18000 and
-- draws the dots itself below 4000 units; above that it shows the engine's own minimap with the same factor sent as
-- 'minimap unitsize' (gui_pip.lua:261-262, 16853-16865). Two code paths, so two populations: to ~3600 (widget) and
-- to ~8000 (engine), with a paused hold after each.
local GUI2_POP1   = 3555
local GUI2_POP2   = 4400
local CHEAT_FRAME = 730     -- Phase A -> B.  Every cheat-sensitive stock branch is
                            -- behind this (cheat-impact.md).  /DumpState is the only
                            -- thing in the design that needs cheats.
local CHUNK       = 7000    -- SendToUnsynced string chunk

local fmt   = string.format
local sort  = table.sort
local concat= table.concat

-- 7 Sep 2026: every float as its exact 32 bits, eight hex characters in the byte order
-- VFS.PackF32 writes (little-endian). MEASURED before this: the engine's string.format
-- routes 'g' through its own fixed-decimal formatter (lstrlib.cpp:791 ->
-- LuaUser.cpp spring_lua_format), so '%.9g' wrote nine DECIMALS and every value below
-- 0.01 lost significant digits - 2.8% of ori, 5.9% of fori and 3.2% of pc values in
-- the baseline stream were rounded below float32 precision. Hex loses nothing and the
-- wrapper decodes it for display; the comparison stays a text comparison.
local PF32, sbyte = VFS.PackF32, string.byte
local function g(v) local a, b, c, d = sbyte(PF32(v or 0), 1, 4); return fmt('%02x%02x%02x%02x', a, b, c, d) end

-- 9q (16 Sep 2026): the two Gaia MoveCtrl units of the paused-singlestep view record (the
-- 'q9-units' phase, gadget:RecvLuaMsg and the unsynced state machine in gadget:Update). A -> B is
-- the test unit's teleport between frames while paused; C -> D is the reference unit's move inside
-- the stepped GameFrame. Far-left column: hm cell gx=0, gz=11 (+260); no unit at any checkpoint
-- from S 2880 to END in the 1024-elmo cells (0,7)..(0,9) (measured 16 Sep 2026 over
-- baseline-v3/h1-chk_results.txt), 1600 elmos from the box pocket and 1700 from the pick camera.
-- Declared before the split, so each half holds its own copy.
-- B11 / C2-VIEW (25 Sep 2026, gui2): seven stock-visual components, each a held-frame capture after the records' cut
-- at 360 (see 'gui2-c2view' below and the c2 holds of the unsynced half). The scenes stand on a strip of ground levelled
-- to the 9q spot's own height along z 8650 (x 800-3100) and the icon scene far east (x 4552); every measured unit is
-- team 1 (the capture measures' colour), held under MoveCtrl, hold fire.
local C2 = { z = 8650, d = 200, root = 1352, plate = 2152, sel = 1752, shield = 2552, terrain = 2952, icons = 4552,
             -- 26 Sep 2026: the self-D bot 1000 south of the icon spot (land, flat 56-66)
             selfd = 4552, selfdz = 9650,
             gx = nil, gz = nil, shieldArmed = false, u = {} }
local Q9 = { ax = 320, az = 8600, bx = 384, bz = 8600, cx = 320, cz = 8700, dx = 384, dz = 8700,
             test = nil, ref = nil, armed = false,
             -- B22 (24 Sep 2026, gui2): the unit created INSIDE the stepped frame at E and the static reference F
             -- for the second capture '9r' (see the 9q hold in the unsynced gadget:Update)
             -- E and F differ in x as well as z (measured 24 Sep 2026: with both at x=352 the anchors shared one screen
             -- column and a missing E still read 'A' from F's pixels under the 9q measure)
             ex = 300, ez = 9000, fx = 404, fz = 9100, sref = nil, armedCreate = false, created = nil, armedKill = false }

-- B7 / C2-DIRECT (24 Sep 2026, from the test session's review): getters a port may answer from copies instead of the
-- live state, read as checkpoint columns on the 'w' pattern by BOTH projections (synced 'dg', unsynced 'dg'). The
-- values that change: the ground extremes, the terraform block's centre (3100, 1400: LevelHeightMap at f=360, the
-- whole-map change at f=4530) through GetGroundInfo, GetGroundNormal's slope and two ground traces across the block,
-- team 1's current unit count (GetTeamMaxUnits' second return); the switches flip late ('late-switches', f=4501, read
-- from the f=4620 column on, see there). The start box, the start position and the original height never change: a
-- port's copy must still answer them (constant columns, justified here). Every value hex-float or verbatim.
local function pk(...) return { n = select('#', ...), ... } end
local function dgv(v)
	if type(v) == 'number' then return g(v) elseif type(v) == 'boolean' then return v and '1' or '0'
	elseif v == nil then return 'nil' else return tostring(v) end
end
local function dgj(t) local o = {} for i = 1, t.n do o[i] = dgv(t[i]) end return concat(o, ',') end
-- SHARED by both halves (defined before the synced/unsynced split; measured 24 Sep 2026: defined after SIDES inside
-- the synced section, the unsynced projection failed at every checkpoint and lost the PERLEG and AI records after it).
-- lagging = true adds the ground normal and the two ground traces to the line (the synced projection: the synced
-- heightmap); the unsynced projection writes them as its own 'dgu' line instead (dguLine), which the wrapper defers
-- at the checkpoints where the synced grid or the player's team state moved, exactly like uhm/uhmt: an unsynced
-- handle's ground reads come from the unsynced corner heightmap, refilled once per main-loop iteration.
local function dgLine(f, lagging)
	local parts = {
		dgj(pk(Spring.GetGroundExtremes())),
		dgj(pk(Spring.GetGroundInfo(3100, 1400))),
	}
	if lagging then
		parts[#parts + 1] = dgj(pk(Spring.GetGroundNormal(3100, 1400)))
		parts[#parts + 1] = dgj(pk(Spring.TraceRayGroundInDirection(3000, 400, 1300, 0.6, -0.8, 0)))
		parts[#parts + 1] = dgj(pk(Spring.TraceRayGroundBetweenPositions(2900, 300, 1200, 3300, -120, 1600)))
	end
	local more = {
		dgj(pk(Spring.GetGroundOrigHeight(3100, 1400))),
		dgj(pk(Spring.GetTeamMaxUnits(1 --[[ team 1: SIDES[2] of the synced section ]]))),
		dgj(pk(Spring.GetAllyTeamStartBox(0))),
		dgj(pk(Spring.GetTeamStartPosition(1 --[[ team 1: SIDES[2] of the synced section ]]))),
		-- (30 Sep 2026: AreHelperAIsEnabled dropped - operator, 29 Sep 2026: no Lua file in BAR.sdd calls it, so a stale
		-- answer has no player impact in this game; every switch that changes it also silences Spring.SendCommands)
	}
	for _, m in ipairs(more) do parts[#parts + 1] = m end
	-- the switches (god mode's three booleans, dev Lua, edit defs): sent to the server at f=4501, executed by every
	-- client at the frame the server reads them, at most the server's lead later (30 frames, 59 measured after a
	-- suspension burst), so the column is written at every checkpoint up to 4500 and from 4620 on and never in between
	if f <= 4500 or f >= 4620 then
		parts[#parts + 1] = dgj(pk(Spring.IsGodModeEnabled()))
		parts[#parts + 1] = dgj(pk(Spring.IsDevLuaEnabled()))
		parts[#parts + 1] = dgj(pk(Spring.IsEditDefsEnabled()))
	end
	return concat(parts, ' ')
end
-- B9 / C2-UNWRAPPED (24 Sep 2026): the metal-map getters (LuaMetalMap.cpp, read entries in both projections) as one
-- column: the map's metal size, the amount and the extraction at metal square (25, 100) (elmos (400, 1600), the
-- empty coastal strip); 'metal-write' (f=4535) sets that square's amount, so the column changes once, late.
local function mmLine()
	return concat({ dgj(pk(Spring.GetMetalMapSize())), dgj(pk(Spring.GetMetalAmount(25, 100))),
	                dgj(pk(Spring.GetMetalExtraction(25, 100))) }, ' ')
end
-- C1 (30 Sep 2026): the two sample grids as one string each - the 16 x 16 grid of the S block's 'hm' line and the 25
-- points of its 'hmt' line (R1-064) - read by whichever half calls them (synced: the synced heightmap; unsynced: the
-- unsynced corner heightmap). Used by the paused END read (see endRead in the unsynced half).
local function gridHM()
	local hm = {}
	for gx = 0, 15 do
		for gz = 0, 15 do
			hm[#hm + 1] = g(Spring.GetGroundHeight((gx + 0.5) * Game.mapSizeX / 16, (gz + 0.5) * Game.mapSizeZ / 16))
		end
	end
	return concat(hm, ' ')
end
local function gridHMT()
	local hmt = {}
	for tx = 2900, 3300, 100 do
		for tz = 1200, 1600, 100 do
			hmt[#hmt + 1] = g(Spring.GetGroundHeight(tx, tz))
		end
	end
	return concat(hmt, ' ')
end
-- the ground normal and the two ground traces across the terraform block (see dgLine): the synced projection writes
-- them inline in 'dg'; the unsynced side reads them only at the paused END read (C1, 30 Sep 2026: 'dgu' there)
local function dguLine()
	return concat({ dgj(pk(Spring.GetGroundNormal(3100, 1400))),
	                dgj(pk(Spring.TraceRayGroundInDirection(3000, 400, 1300, 0.6, -0.8, 0))),
	                dgj(pk(Spring.TraceRayGroundBetweenPositions(2900, 300, 1200, 3300, -120, 1600))) }, ' ')
end

--------------------------------------------------------------------------------
if gadgetHandler:IsSyncedCode() then
--------------------------------------------------------------------------------

-- LAND MOVE (2 Sep 2026): both army boxes now lie on the flat shelf east of x 7000,
-- heights 52-80 on the 16x16 hm grid (cells x 7296/8064, z 1152-3456). Their old
-- boxes (x 1200-2600 / 3800-5200, z 1000-1800) were water about 85 deep: at S 60 the
-- baseline recorded 154 of 184 team-0 and 160 of 185 team-1 units below y 0 (median
-- y -85 / -73), and CMoveMath::GroundSpeedMod returns 0 wherever -height exceeds the
-- move class depth (GroundMoveMath.cpp:20-21; depth = the movedef maxWaterDepth,
-- MoveDefHandler.cpp:217/232/237), so by S 600 none of the 60 bots per side and at
-- most three of the 40 vehicles had moved: every walking order was inert. Only the
-- surface roles (hovers, ships, air), the amphibs and the COMMANDERBOT class walked.
-- Ships and subs keep their explicit water boxes (z 3600-4700); statics, factories,
-- corpse rows, silos, anti and SIDE3 keep their coordinates. Same 1200 gap, now in z.
local SIDES = {
	{ team = 0, x0 = 7000, x1 = 8400, z0 = 1000, z1 = 1800, tx = 7700, tz = 3400 },
	{ team = 1, x0 = 7000, x1 = 8400, z0 = 3000, z1 = 3800, tx = 7700, tz = 1400 },
}
local SIDE3 = { team = 2, x0 = 2800, x1 = 3600, z0 = 2400, z1 = 2800, tx = 3200, tz = 1600 }

-- W2 sampling: nine more teams whose only job is to DIE, on a stagger, under load.
-- One commander each. The stagger matters more than the count - a parked whole-event
-- record re-invoked at drain (W2's shape) needs deliveries spread across the run, not
-- nine at the same frame.
local EXTRA_TEAMS = { 3, 4, 5, 6, 7, 8, 9, 10, 11 }
local EXTRA_KILL_AT = {}
for i, t in ipairs(EXTRA_TEAMS) do EXTRA_KILL_AT[300 + (i - 1) * 90] = t end

-- All-COB rosters left catalog G4 (Cob2Lua / LUS bridge) structurally unexercised,
-- so the roster carries LUS units too.
local pendingMoveFailed = {}   -- row 720, filled by the UnitMoveFailed callin below
local ROLES = {
	bots      = { 'armpw',    'corak'    },
	vehicles  = { 'armstump', 'corraid'  },
	aa        = { 'armjeth',  'corcrash' },
	bombers   = { 'armthund', 'corshad'  },
	hovers    = { 'armsh',    'corsh'    },
	builders  = { 'armck',    'corck'    },
	rez       = { 'armrectr', 'cornecro' },   -- A7/C5: canresurrect=true (unit defs line 10); armck/corck have none
	radar     = { 'armrad',   'corrad'   },
	jammer    = { 'armjamt',  'corjamt'  },
	beam      = { 'armllt',   'corhllt'  },
	shield    = { 'armgate',  'corgate'  },
	transport = { 'armatlas', 'corvalk'  },
	ships     = { 'armpt',    'corpt'    },
	subs      = { 'armsub',   'corsub'   },
	amphib    = { 'armamph',  'coramph'  },
	commander = { 'armcom',   'corcom'   },
	-- G4: the bridge needs LUS-scripted units. BAR ships 31 .lua unit scripts; an
	-- all-COB roster left Cob2Lua/lua-journal#0 with no traffic at all.
	-- VERIFIED LUS (scripts/<name>.lua exists): armfark/corfast were COB and would
	-- have left G4 dead while looking covered.
	lus       = { 'armdecom', 'corpun'   },
	factory   = { 'armlab',   'corlab'   },   -- corlab is LUS, so C2 and G4 overlap
	seismic   = { 'armsd',    'corsd'    },   -- F1b: the ONLY units with seismicdistance
}

-- ROW 720 (2 Sep 2026): register every roster def for the expensive callins, or
-- gadget:UnitMoveFailed is never delivered (LuaHandle.cpp:1971).
function gadget:Initialize()
	for _, pair in pairs(ROLES) do
		for _, nm in ipairs(pair) do
			local d = UnitDefNames[nm]
			if d and Script.SetWatchUnit then Script.SetWatchUnit(d.id, true) end
		end
	end
	-- BAR's gadget handler lists UnitMoveFailed among its OPTIONAL callins and leaves it
	-- commented out (luarules/gadgets.lua:228-232), so gadget:UnitMoveFailed is never
	-- dispatched. The handler exposes the real global table (gadgets.lua:602); the
	-- callin is defined there directly and the engine told to re-check it
	-- (Script.UpdateCallIn -> CLuaHandle::UpdateCallIn registers the listener).
	_G.UnitMoveFailed = function(u, d, t)
		pendingMoveFailed[#pendingMoveFailed + 1] = fmt('umf %d %d %d', u, d, t)
	end
	if Script.UpdateCallIn then Script.UpdateCallIn('UnitMoveFailed') end
end

local spawned, sideOf = {}, {}
local mcArmed = false

local function defID(name)
	local d = UnitDefNames[name]
	return d and d.id
end
local function ground(x, z) return Spring.GetGroundHeight(x, z) or 0 end

local function spawnRole(role, si, count, x0, x1, z0, z1, team)
	local side = SIDES[si] or SIDE3
	local nm = ROLES[role] and ROLES[role][((si - 1) % 2) + 1]
	local id = nm and defID(nm)
	if not id then return 0 end
	spawned[role] = spawned[role] or {}
	x0 = x0 or side.x0; x1 = x1 or side.x1
	z0 = z0 or side.z0; z1 = z1 or side.z1
	team = team or side.team
	local made = 0
	for i = 1, count do
		local x = x0 + ((i * 97 + count * 13) % math.max(x1 - x0, 1))
		local z = z0 + ((i * 61) % math.max(z1 - z0, 1))
		local u = Spring.CreateUnit(id, x, ground(x, z), z, 0, team)
		if u then
			spawned[role][#spawned[role] + 1] = u
			sideOf[u] = si
			made = made + 1
		end
	end
	return made
end

local function orderRole(role, si, cmd, params)
	for _, u in ipairs(spawned[role] or {}) do
		if sideOf[u] == si and Spring.ValidUnitID(u) then
			Spring.GiveOrderToUnit(u, cmd, params, 0)
		end
	end
end

-- pcall localises a failing scripted action instead of killing all later coverage.
-- The ok/FAILED token is a RECORDED OUTCOME, not a verdict; the wrapper decides.
-- The marker is folded into the following checkpoint block, which already carries
-- live fields, so no PHASE line is a standalone constant 'ok'.
local pendingPhases = {}
-- Unit 8 idea 1 (the operator's rulings 46 and 48, 1-2 Oct 2026): the 'tax-steps' scene's state (see the phase at 4797) and
-- its build-step callin, registered by that phase and removed at 4800. The callin spends and refuses the way BAR's
-- game_tax_resource_sharing.lua:234-271 does, at the modoption's recommended rate (0.4; the gadget itself is off here,
-- tax_resource_sharing_amount 0, and would not tax a team's own builds): refuse when the builder team's metal or energy
-- is below tax + cost * part, else spend the tax through the builder (Spring.UseUnitResource); only for the scene's four
-- builders, every other step is answered true. The budget - Gaia's metal at 2.5 C, C = the metal of a full-speed step
-- (armck 80 on armsolar: 155 * (80/30) / 2600) - is set in GameFrame before the frame's steps and again by the frame's
-- first callin, after reading what landed on it (the extractor's slow update runs before the builders; the incomes
-- seen are added back at 4800).
local tax = nil
local TAX_RATE = 0.4
local function f32(x) return VFS.UnpackF32(VFS.PackF32(x)) end   -- the engine's own rounding (its resources are float32)
local function taxCallin(_, builderID, builderTeam, unitID, unitDefID, part)
	local t = tax
	local k = t and t.set[builderID]
	if not k then return true end
	local f = Spring.GetGameFrame() or -1
	if t.frame ~= f then
		-- the frame's first callin: what landed on the budget since it was set (the extractor's slow update runs before
		-- the builders), then the budget again
		local live = Spring.GetTeamResources(t.team, 'metal') or 0
		t.incomes[#t.incomes + 1] = live - t.budget
		t.frame = f
		Spring.SetTeamResource(t.team, 'm', t.budget)
	end
	t.callins = t.callins + 1
	local ud = UnitDefs[unitDefID]
	local metalCost, energyCost = ud and ud.metalCost or 0, ud and ud.energyCost or 0
	local metalTax, energyTax = metalCost * part * TAX_RATE, energyCost * part * TAX_RATE
	local curM = Spring.GetTeamResources(builderTeam, 'metal') or 0
	local curE = Spring.GetTeamResources(builderTeam, 'energy') or 0
	if curM < (metalTax + metalCost * part) or curE < (energyTax + energyCost * part) then
		t.refused = t.refused + 1
		t.seq[#t.seq + 1] = fmt('%d:%dr', f, k)
		return false
	end
	Spring.UseUnitResource(builderID, 'metal', metalTax)
	Spring.UseUnitResource(builderID, 'energy', energyTax)
	t.taxPaid = t.taxPaid + metalTax
	t.allowed = t.allowed + 1
	t.seq[#t.seq + 1] = fmt('%d:%da', f, k)
	return true
end
-- Unit 8 idea 2 (the operator's ruling 46, 1 Oct 2026): the synced LOS listener's counts, per (frame, kind, allyteam),
-- written at the next checkpoint ('losev' lines); the listener itself is registered by the 'los-listen' phase at 4780.
-- 2 Oct 2026: only the deliveries of its source scene's units are counted - the B17/B20 floor scene of 4797 (the ghosted
-- teeth, the transports and their cargo), the set taken at the first delivery after that scene's phase - so that the
-- other late scenes' units, which enter allyteam 2's global LOS like any unit, leave the lines alone (MEASURED: the tax
-- scene's eight units moved 'losev 4797 in 1 817' / 'in 2 1617' to 825 / 1625, run 20261002-070857).
local losCounts = {}
local losSource = nil
local function losFromSource(unitID)
	if not losSource then
		if not spawned.floorGhosts then return false end   -- before the floor scene: nothing of it to count
		losSource = {}
		for _, u in ipairs(spawned.floorGhosts) do losSource[u] = true end
		for _, t in ipairs(spawned.floorTransports or {}) do
			losSource[t] = true
			for _, c in ipairs(Spring.GetUnitIsTransporting(t) or {}) do losSource[c] = true end
		end
	end
	return losSource[unitID] == true
end
local function losListener(kind)
	return function(unitID, unitTeam, allyTeam, unitDefID)
		if not losFromSource(unitID) then return end
		local k = fmt('%d %s %d', Spring.GetGameFrame() or -1, kind, allyTeam or -1)
		losCounts[k] = (losCounts[k] or 0) + 1
	end
end
-- Unit 8 idea 3 (see 'defedit-midphase', 4797): the def edit made inside the SlowUpdate phase, from the engine's own cloak
-- callin; registered by that phase and removed at 4800 (BAR's unit_cloak answers first, layer 0: it charges cloakCost/2 of
-- the unit's energy - 5 for a dragon's eye, Gaia has 98000 - and refuses a unit with an enemy within its decloak distance;
-- none on the beach)
local function defeditCloak(_, unitID, enemyID)
	if spawned.defeditSet and spawned.defeditSet[unitID] and spawned.defeditDef and Spring.IsEditDefsEnabled and Spring.IsEditDefsEnabled() then
		local d = UnitDefs[spawned.defeditDef]
		d.autoHeal = (d.autoHeal == 0) and 10 or 0
		spawned.defeditToggles = (spawned.defeditToggles or 0) + 1
	end
	return true
end
-- P3-5: the live unit set at the PREVIOUS checkpoint, so the lifecycle edge can be
-- recorded. nil on the first checkpoint, which emits no `ulife` records by design -
-- there is no previous set to have left.
local prevUnits = nil
-- gui2 (16 Sep 2026): the capture leg's game keeps only the static content ('globallos', 'spawn') and its own
-- 'gui2-*' phases. MEASURED: with 'fight' (f=90) and 'burst' (f=150) running, a 9q hold that landed on f=175
-- under full machine load (the pause command took ~370 ms through the loopback, against ~130 ms alone) caught
-- the team-1 commander's icon in a wall-clock damage tint; with a quiet window the landing frame cannot matter.
local GUI2_KEEP = { globallos = true }   -- 'spawn' dropped too (16 Sep 2026): its idle armies exchange fire, and a damage flash is wall-clock
local function phase(f, name, fn)
	if GUI2 and not GUI2_KEEP[name] and name:sub(1, 5) ~= 'gui2-' then return end
	if PACE then return end   -- the 60% leg (30 Sep 2026): no phase of the checker's; the load is the bench gadget's
	if PL and name:sub(1, 3) ~= 'pl-' then return end   -- pl (25 Sep 2026): only its own phases (a player's team 0 and a NullAI team 1)
	local ok = pcall(fn)
	pendingPhases[#pendingPhases + 1] = fmt('ph %d %s %s', f, name, ok and 'ok' or 'FAILED')
end

-- ------------------------- S: synced projection -----------------------------
-- ROW 720 (2 Sep 2026): UnitMoveFailed reaches a Lua handle only for unit defs on
-- its watch list (LuaHandle.cpp:1965-1972), and Script.SetWatchUnit is registered
-- for synced Lua only (LuaHandleSynced.cpp:478), so the widget callin in the L view
-- could never fire (0 deliveries in every baseline). The record lives HERE now: one
-- 'umf <unit> <def> <team>' line per delivery, flushed into the next S block.
function gadget:UnitMoveFailed(u, d, t)
	pendingMoveFailed[#pendingMoveFailed + 1] = fmt('umf %d %d %d', u, d, t)
end

local function projectSynced(f)
	local o, n = {}, 0
	local function put(s) n = n + 1; o[n] = s end

	for i = 1, #pendingPhases do put(pendingPhases[i]) end
	pendingPhases = {}
	sort(pendingMoveFailed)
	for i = 1, #pendingMoveFailed do put(pendingMoveFailed[i]) end
	pendingMoveFailed = {}

	local us = Spring.GetAllUnits()
	sort(us)
	for _, u in ipairs(us) do
		local x, y, z    = Spring.GetUnitPosition(u)
		local vx, vy, vz = Spring.GetUnitVelocity(u)
		local hp, _, para, _, bld = Spring.GetUnitHealth(u)
		put(fmt('u %d %d %d %d %s %s %s %s %s %s %s %s %s %d %d %d',
			u, Spring.GetUnitDefID(u) or -1, Spring.GetUnitTeam(u) or -1,
			Spring.GetUnitAllyTeam(u) or -1,
			g(x), g(y), g(z), g(vx), g(vy), g(vz),
			g(hp), g(para), g(bld),
			Spring.GetUnitHeading(u) or 0,
			Spring.GetUnitIsStunned(u) and 1 or 0,
			Spring.GetUnitIsCloaked(u) and 1 or 0))
		-- R1-078 (6 Sep 2026): the instrumented orientation and mid/aim fields of
		-- CSolidObject (rts/Sim/Objects/SolidObject.h:412-423 frontdir, rightdir, updir,
		-- midPos, aimPos; :374 buildFacing; heading is on the 'u' line above) as raw
		-- values at EVERY S checkpoint, every unit, no condition. Until now they were
		-- compared only in the two dump frames (855, 1320), so a fault that moved them at
		-- any other time was visible only through the engine's sync checksum (NETMSG 33),
		-- which hashes the SEQUENCE of synced writes and so also fails a same-values
		-- reorder. Same values in a different write order give the same line here.
		-- GetUnitVectors packs frontdir, updir, rightdir (LuaSyncedRead.cpp:4469);
		-- GetUnitPosition(u, true, true) returns pos, midPos, aimPos (:521).
		local fr, up, rt = Spring.GetUnitVectors(u)
		local _, _, _, mx, my, mz, ax, ay, az = Spring.GetUnitPosition(u, true, true)
		put(fmt('ori %d %s %s %s %s %s %s %s %s %s %s %s %s %s %s %s %d', u,
			g(fr and fr[1]), g(fr and fr[2]), g(fr and fr[3]),
			g(up and up[1]), g(up and up[2]), g(up and up[3]),
			g(rt and rt[1]), g(rt and rt[2]), g(rt and rt[3]),
			g(mx), g(my), g(mz), g(ax), g(ay), g(az),
			Spring.GetUnitBuildFacing(u) or -1))
		-- N3-003 (7 Sep 2026): the activation flag every upkeep system is gated by
		-- (CUnit::Activate / Deactivate, rts/Sim/Units/Unit.cpp:2385 / 2402): radar,
		-- jammer, cloak and resource drain follow it. Raw flag per unit at every S
		-- checkpoint (moved from SD on 7 Sep 2026: the late jammer's scripted off at
		-- f=4620 and on at f=4680 fall between the SD checkpoints 4560 and 4800,
		-- so at 240-frame resolution the cadence was invisible). Same field for every
		-- unit, no unit-specific condition.
		put(fmt('act %d %d', u, Spring.GetUnitIsActive(u) and 1 or 0))
	end

	-- P3-5: UNIT LIFECYCLE EDGE. The `u` records above are the LIVE set, so a unit
	-- that left it is simply absent and nothing says HOW it left. This records the
	-- transition for every id that was present at the previous checkpoint and is not
	-- present now:
	--     2  GetUnitIsDead true   - dying, still resolvable
	--     1  GetUnitIsDead false  - gone from GetAllUnits but NOT dead: transferred,
	--                              given away, or captured
	--     0  GetUnitIsDead nil    - fully released; the id no longer resolves
	-- WHY THIS COLLECTOR EXISTS. It is the live replacement for the E-view
	-- `unitsToBeRemoved` read, which is the recorded collector for the whole W3
	-- cluster (12 findings) and is CONSTANT ZERO on all four legs - the deferred
	-- release set is empty at every checkpoint, so it classifies and detects nothing
	-- (GATE 3 / P1-4). The distinction between released and dead-but-resolvable is
	-- exactly what the W3 findings are about: id reuse across the f=840 recycling
	-- wave, a page alias resolving to the wrong unit, and premature release.
	-- DETERMINISTIC: unit death and release are SYNCED, so which state an id is in at
	-- a given synced frame is fixed by the sim, not by wall clock or thread count.
	local nowset = {}
	for _, u in ipairs(us) do nowset[u] = true end
	if prevUnits then
		local gone = {}
		for u in pairs(prevUnits) do
			if not nowset[u] then gone[#gone + 1] = u end
		end
		sort(gone)
		for _, u in ipairs(gone) do
			local d = Spring.GetUnitIsDead(u)
			put(fmt('ulife %d %d', u, d == nil and 0 or (d and 2 or 1)))
		end
	end
	prevUnits = nowset

	local fs = Spring.GetAllFeatures()
	sort(fs)
	for _, fid in ipairs(fs) do
		local x, y, z = Spring.GetFeaturePosition(fid)
		-- 5th return is reclaimLeft (LuaSyncedRead.cpp GetFeatureResources): the
		-- reclaim progress A7 needs; metal alone says nothing about reclaim.
		local m, _, e, _, rl = Spring.GetFeatureResources(fid)
		put(fmt('f %d %d %s %s %s %s %s %d %s', fid, Spring.GetFeatureDefID(fid) or -1,
			g(x), g(y), g(z), g(m), g(e), Spring.GetFeatureHeading(fid) or 0, g(rl)))
		-- R1-078 (6 Sep 2026): the same instrumented fields for every feature (a feature
		-- is a CSolidObject: frontdir, rightdir, updir, midPos, aimPos), raw, at every S
		-- checkpoint that is a multiple of 600 - every tenth checkpoint, because the map
		-- holds 5,000-12,500 live features per checkpoint (2.77 million 'f' lines in the
		-- baseline stream) and a line per feature per checkpoint would double the 306 MB
		-- stream. GetFeatureDirection returns the transform's Z (front), X (= -rightdir),
		-- Y (up) columns (LuaSyncedRead.cpp:6950); GetFeaturePosition(fid, true, true)
		-- returns pos, midPos, aimPos (:521). No feature-specific condition.
		if f % 600 == 0 then
			local fx, fy, fz, rx, ry, rz, ux, uy, uz = Spring.GetFeatureDirection(fid)
			local _, _, _, mx, my, mz, ax, ay, az = Spring.GetFeaturePosition(fid, true, true)
			put(fmt('fori %d %s %s %s %s %s %s %s %s %s %s %s %s %s %s %s', fid,
				g(fx), g(fy), g(fz), g(rx), g(ry), g(rz), g(ux), g(uy), g(uz),
				g(mx), g(my), g(mz), g(ax), g(ay), g(az)))
		end
	end

	local ps = Spring.GetProjectilesInRectangle(0, 0, Game.mapSizeX, Game.mapSizeZ)
	if ps then
		sort(ps)
		for _, p in ipairs(ps) do
			local x, y, z    = Spring.GetProjectilePosition(p)
			local vx, vy, vz = Spring.GetProjectileVelocity(p)
			put(fmt('p %d %s %s %s %s %s %s %d %d %d %s', p,
				g(x), g(y), g(z), g(vx), g(vy), g(vz),
				Spring.GetProjectileOwnerID(p) or -1,
				Spring.GetProjectileTeamID(p) or -1,
				Spring.GetProjectileIsIntercepted(p) and 1 or 0,
				g(Spring.GetProjectileTimeToLive(p))))
		end
	end

	for _, t in ipairs(Spring.GetTeamList() or {}) do
		local mc, _, _, mi, me = Spring.GetTeamResources(t, 'metal')
		local ec, _, _, ei, ee = Spring.GetTeamResources(t, 'energy')
		local _, _, isDead     = Spring.GetTeamInfo(t, false)
		-- NOTE: AI presence is NOT recorded here. aikill/aireload are unsynced net
		-- actions whose effect lands on a net-timing-dependent frame, so putting
		-- GetAIInfo in a leg-invariant stream made h1 and h4 disagree at f=1260 on
		-- the base build.
		-- P3-10 CORRECTION: this note used to end "It lives in the per-leg block
		-- instead, where it is still compared against that leg's own expected value -
		-- so W9's 'team silently loses its controller' is still detected, just not
		-- cross-leg." That described a design NEVER BUILT. The read was in
		-- gadget:Shutdown, emitting into '#B SHUTDOWN 0' which has no PERLEG suffix
		-- and IS cross-leg compared, and it read 0 for every team on every leg. It
		-- now lives in projectAI, sampled at checkpoints f <= 540 - before either net
		-- action - which is the only window where the value is deterministic.
		put(fmt('t %d %s %s %s %s %s %s %d %d %d', t,
			g(mc), g(mi), g(me), g(ec), g(ei), g(ee),
			Spring.GetTeamUnitCount(t) or -1,
			Spring.GetTeamMaxUnits(t) or -1,
			isDead and 1 or 0))
	end

	-- LOS / radar / air-los on a fixed grid, per allyteam.  Live only because
	-- globalLos is off for allyteams 0 and 1.
	for _, at in ipairs(Spring.GetAllyTeamList() or {}) do
		local row = {}
		for gx = 0, 7 do
			for gz = 0, 7 do
				local x = (gx + 0.5) * Game.mapSizeX / 8
				local z = (gz + 0.5) * Game.mapSizeZ / 8
				row[#row + 1] = fmt('%d%d%d',
					Spring.IsPosInLos(x, 0, z, at)    and 1 or 0,
					Spring.IsPosInRadar(x, 0, z, at)  and 1 or 0,
					Spring.IsPosInAirLos(x, 0, z, at) and 1 or 0)
			end
		end
		put(fmt('los %d %s', at, concat(row, '')))
	end

	-- heightmap on a fixed grid (F3 terraform; compared against the U view)
	local hm = {}
	for gx = 0, 15 do
		for gz = 0, 15 do
			hm[#hm + 1] = g(Spring.GetGroundHeight((gx + 0.5) * Game.mapSizeX / 16,
			                                       (gz + 0.5) * Game.mapSizeZ / 16))
		end
	end
	put('hm ' .. concat(hm, ' '))
	-- R1-064 (6 Sep 2026): the 16 x 16 grid above (spacing mapSize/16, 768 elmos on this
	-- map) has NO sample inside the f=360 terraform rectangle x 2900-3300, z 1200-1600, so
	-- the F3 and R1-064 builds were caught only through the units parked there (measured:
	-- the hm line identical in every block of runs-v3/20260906-005347-quick). These 25
	-- samples, 100 elmos apart, cover the levelled and the adjusted area directly.
	local hmt = {}
	for tx = 2900, 3300, 100 do
		for tz = 1200, 1600, 100 do
			hmt[#hmt + 1] = g(Spring.GetGroundHeight(tx, tz))
		end
	end
	put('hmt ' .. concat(hmt, ' '))

	-- B2 state half: the ally-relation matrix. Spring.SetAlly changes the relation
	-- without raising the TeamChanged callin, so the relation itself is recorded here.
	-- The DELIVERY half (R1-053) is raised only by the NETMSG_ALLIANCE handler
	-- (NetCommands.cpp:1389-1430) from a live player's '/ally' message - sent by the
	-- unsynced half at f=400 and recorded by the widget in the per-leg block. The old
	-- note here that it is unreachable at NumPlayers=1 was wrong (corrected 4 Sep 2026).
	local tl = Spring.GetTeamList() or {}
	for _, a in ipairs(tl) do
		local row = {}
		for _, b in ipairs(tl) do row[#row + 1] = Spring.AreTeamsAllied(a, b) and '1' or '0' end
		put(fmt('ally %d %s', a, concat(row, '')))
	end

	local wx, _, wz, ws = Spring.GetWind()
	put(fmt('w %s %s %s %s %d', g(wx), g(wz), g(ws), g(Spring.GetTidal()),
		Spring.IsGameOver() and 1 or 0))
	put('dg ' .. dgLine(f, true))   -- B7 / C2-DIRECT, see dgLine (synced heightmap: the normal and traces inline)
	-- B12 / N01: the self-destruct countdown of the STOP+SELFD unit while it lives (gui2; -1 once it is gone)
	if spawned.selfdUnit then
		put(fmt('selfd %d %d', spawned.selfdUnit, Spring.ValidUnitID(spawned.selfdUnit) and (Spring.GetUnitSelfDTime(spawned.selfdUnit) or -1) or -1))
	end
	put('mm ' .. mmLine())    -- B9 / C2-UNWRAPPED, see mmLine
	-- Unit 8 idea 5: the 'area-shield' scene's gate (its shield's enabled state and power), the area weapon id, the two
	-- areas' shield lists and the bots' healths (the eight under the gate, then the one outside)
	if spawned.areaGate then
		local en, pw = 'x', 'x'
		if Spring.ValidUnitID(spawned.areaGate) then local e, p = Spring.GetUnitShieldState(spawned.areaGate, 1); en = tostring(e); pw = g(p or -1) end
		local hs = {}
		for i, u in ipairs(spawned.areaBots or {}) do hs[i] = Spring.ValidUnitID(u) and g(Spring.GetUnitHealth(u) or -1) or 'x' end
		put(fmt('areashield %s %s %s %s %s %s', en, pw, tostring(spawned.areaWeapon), spawned.areaSupA or 'x', spawned.areaSupB or 'x', concat(hs, ',')))
	end
	-- Unit 8 idea 1: the 'tax-steps' scene's record (the phase at 4797): the callins' answers in order, the tax paid, the
	-- incomes seen by the frames' first callins, Gaia's metal at the start of each frame after the first, the nanoframes'
	-- build progress and the value Gaia's metal was restored to
	if tax then
		local t = tax
		local inc, left, bld = {}, {}, {}
		for i, v in ipairs(t.incomes) do inc[i] = g(v) end
		for _, fr in ipairs({ 4798, 4799, 4800 }) do left[#left + 1] = t.atFrame[fr] and g(t.atFrame[fr]) or 'x' end
		for i, u in ipairs(t.frames) do bld[i] = Spring.ValidUnitID(u) and g(select(5, Spring.GetUnitHealth(u)) or -1) or 'x' end
		put(fmt('taxstep %d %d %d %d %s %s %s %s %s %s', t.created, t.callins, t.allowed, t.refused,
			#t.seq > 0 and concat(t.seq, ',') or 'none', g(t.taxPaid), #inc > 0 and concat(inc, ',') or 'none',
			concat(left, ','), concat(bld, ','), t.restored and g(t.restored) or 'x'))
	end
	-- Unit 8 idea 2: the synced LOS listener's deliveries since the last checkpoint (see losListener above)
	local lk = {}
	for k in pairs(losCounts) do lk[#lk + 1] = k end
	sort(lk)
	for i = 1, #lk do put(fmt('losev %s %d', lk[i], losCounts[lk[i]])) end
	losCounts = {}
	-- Unit 8 idea 3: the 'defedit-midphase' scene's toggles, the def's autoHeal now and the eyes' healths (the phase at 4797)
	if spawned.defeditSpies and spawned.defeditDef then
		local hs = {}
		for i, u in ipairs(spawned.defeditSpies) do hs[i] = Spring.ValidUnitID(u) and g(Spring.GetUnitHealth(u) or -1) or 'x' end
		put(fmt('defedit %d %s %s', spawned.defeditToggles or 0, g(UnitDefs[spawned.defeditDef].autoHeal or -1), concat(hs, ',')))
	end
	-- Unit 8 idea 6 (the operator's ruling 46, 1 Oct 2026): a weapon's line of fire across the 'p13-lof' blocker (see the
	-- phase at 4797): a horizontal segment 30 above the flat beach from (992, y, 9300) to (992, y, 9600), the blocker's
	-- box (half-widths 4) centred on x 992 by the engine's two translations - 0 (blocked) on the base; a line-of-fire
	-- prefilter that adds the midpoint and volume offsets before translating puts the box at 1000 and answers 1.
	if spawned.p13Shooter and Spring.ValidUnitID(spawned.p13Shooter) and spawned.p13Y then
		local free = Spring.GetUnitWeaponHaveFreeLineOfFire(spawned.p13Shooter, 1, 992, spawned.p13Y, 9300, 992, spawned.p13Y, 9600)
		put(fmt('lof %s', free == nil and 'nil' or (free and '1' or '0')))
	end

	return concat(o, '\n')
end

-- ---------------------- SD: deep synced projection --------------------------
-- Uniform projections over the same object classes, through the read paths the
-- light checkpoint does not touch.  Every field is recorded for every member.
local function projectSyncedDeep(f)
	local o, n = {}, 0
	local function put(s) n = n + 1; o[n] = s end

	local us = Spring.GetAllUnits()
	sort(us)
	for _, u in ipairs(us) do
		-- W10: weapon state + vectors for EVERY weapon of every unit.
		local ud = UnitDefs[Spring.GetUnitDefID(u) or -1]
		local nw = (ud and ud.weapons and #ud.weapons) or 0
		for wi = 1, nw do
			local px, py, pz, dx, dy, dz = Spring.GetUnitWeaponVectors(u, wi)
			local tType, isUser, target = Spring.GetUnitWeaponTarget(u, wi)
			put(fmt('wpn %d %d %s %s %s %s %s %s %s %s %s %s',
				u, wi, g(px), g(py), g(pz), g(dx), g(dy), g(dz),
				tostring(tType), tostring(isUser), tostring(target),
				tostring(Spring.GetUnitWeaponState(u, wi, 'reloadState'))))
		end
		-- CmdQueueSnapshotStale / W14 / C5: the real command queue.
		local cmds = Spring.GetUnitCommands(u, 4)
		if type(cmds) == 'table' then
			for ci, c in ipairs(cmds) do
				local ps = {}
				for _, v in ipairs(c.params or {}) do ps[#ps + 1] = g(v) end
				-- P3-3: c.options is pushed by PackCommand and was discarded, so two
				-- commands differing ONLY in their option bits compared equal.
				put(fmt('cmd %d %d %s %s %s %s', u, ci, tostring(c.id), tostring(c.tag),
					tostring(type(c.options) == 'table' and c.options.coded or c.options),
					concat(ps, ',')))
			end
		end
		-- W1: movetype / path state.
		local mt = Spring.GetUnitMoveTypeData(u)
		if type(mt) == 'table' then
			-- P3-4: currwaypoint/nextwaypoint are returned by GetUnitMoveTypeData and
			-- were never recorded, which is why FW-W1 and the QTPFS rows leaned on the
			-- dump for waypoint state instead of on a contract API.
			put(fmt('mt %d %s %s %s %s %s %s %s %s %s %s %s', u,
				g(mt.goalx), g(mt.goaly), g(mt.goalz),
				tostring(mt.progressState), g(mt.maxSpeed),
				g(mt.currwaypointx), g(mt.currwaypointy), g(mt.currwaypointz),
				g(mt.nextwaypointx), g(mt.nextwaypointy), g(mt.nextwaypointz)))
		end
		-- W11 / piece-upload-latch: piece transforms from the SYNCED side.
		local pieces = Spring.GetUnitPieceList(u)
		if type(pieces) == 'table' then
			for pi = 1, math.min(#pieces, 6) do
				local x, y, z, dxx, dyy, dzz = Spring.GetUnitPiecePosDir(u, pi)
				put(fmt('pc %d %d %s %s %s %s %s %s', u, pi, g(x), g(y), g(z), g(dxx), g(dyy), g(dzz)))
			end
		end
		-- reload-state-reset / A3F116 class: unit rules params.
		local rp = Spring.GetUnitRulesParams(u)
		if type(rp) == 'table' then
			local keys = {}
			for k in pairs(rp) do keys[#keys + 1] = tostring(k) end
			sort(keys)
			local parts = {}
			for _, k in ipairs(keys) do parts[#parts + 1] = k .. '=' .. tostring(rp[k]) end
			if #parts > 0 then put(fmt('rp %d %s', u, concat(parts, ','))) end
		end
	end

	-- W20: build-placement validity on a fixed probe grid (O088's TestUnitBuildSquare).
	local bd = UnitDefNames['armsolar']
	if bd then
		for gx = 0, 5 do
			for gz = 0, 5 do
				local x = (gx + 0.5) * Game.mapSizeX / 6
				local z = (gz + 0.5) * Game.mapSizeZ / 6
				put(fmt('tbo %d %d %s', gx, gz, tostring(Spring.TestBuildOrder(bd.id, x, 0, z, 1))))
			end
		end
	end

	-- game/team rules params
	local grp = Spring.GetGameRulesParams()
	if type(grp) == 'table' then
		local keys = {}
		for k in pairs(grp) do keys[#keys + 1] = tostring(k) end
		sort(keys)
		for _, k in ipairs(keys) do put(fmt('grp %s=%s', k, tostring(grp[k]))) end
	end

	-- SYNCED-cache-staleness / SyncedScalarCache / O044: the pinned KEY CLASS published into the SYNCED bridge
	-- (_G.chkora.f / [1] / .s) is written at the top of gadget:GameFrame on EVERY frame since 24 Sep 2026 (until
	-- then here, at each 60-frame checkpoint). The unsynced half reads the class back inside its RecvFromSynced
	-- delivery and records (published, read_frame) as raw fields; it NEVER differences them - the wrapper
	-- computes the lag. Per frame because a delivery late by less than 60 frames read the same value before.

	return concat(o, '\n')
end

local function shipDeep(f)
	local s = projectSyncedDeep(f)
	SendToUnsynced('chkD0', f)
	local i, len = 1, #s
	while i <= len do
		SendToUnsynced('chkDx', s:sub(i, i + CHUNK - 1))
		i = i + CHUNK
	end
	SendToUnsynced('chkD1', f)
end

local function ship(f)
	local s = projectSynced(f)
	SendToUnsynced('chkS0', f)
	local i, len = 1, #s
	while i <= len do
		SendToUnsynced('chkSx', s:sub(i, i + CHUNK - 1))
		i = i + CHUNK
	end
	SendToUnsynced('chkS1', f)
end

-- the 60% leg's unit limit (9 Nov 2026, the operator): the bench (the snapshot and its copies, tools\h8-load) needs more
-- units on team 0 than its share of the engine's 32,000 (BAR's game_dynamic_maxunits.lua gives each team its split at
-- Initialize, at most the start script's maxunits). At f=1 - after every gadget's Initialize, while the leg holds at f=1
-- and long before the bench spawns at 300 - team 0's limit is raised to the start script's chk_pace_team0_limit by moving
-- the difference from teams 1, 2 and 3 in equal shares (Spring.TransferTeamMaxUnits: only the limits move; no unit,
-- resource or alliance changes). Absent, 0 or not above team 0's limit: nothing moves. The donors keep room for their own
-- units: make_h8_snapshot.py prints each team's most units at once until the quit.
local function paceTeam0Limit()
	local want = math.floor(tonumber(MODOPTS.chk_pace_team0_limit) or 0)
	local have = Spring.GetTeamMaxUnits(0) or 0
	if want <= have then return end
	local share = math.ceil((want - have) / 3)
	for t = 1, 3 do Spring.TransferTeamMaxUnits(t, 0, share) end
end

-- ------------------------------ timeline ------------------------------------
function gadget:GameFrame(f)
	-- the 60% leg (9 Nov 2026): its unit limit at f=1 (paceTeam0Limit above), then nothing more of the synced half
	if PACE then if f == 1 then paceTeam0Limit() end return end   -- the 60% leg (30 Sep 2026): the synced half records nothing (6.1K units; the timing raw file is the unsynced half's)

	-- SYNCED bridge (R1-032 / O044), published every frame since 24 Sep 2026: see the note in projectSynced.
	_G.chkora = _G.chkora or {}
	_G.chkora.f = f
	_G.chkora[1] = f          -- numeric key: O044's lua_tostring-in-place defect
	_G.chkora.s = tostring(f)

	-- 9q: the reference unit's move INSIDE the stepped GameFrame (armed by 'chkora:9q:arm' while paused)
	if Q9.armed then
		Q9.armed = false
		if Q9.ref then Spring.MoveCtrl.SetPosition(Q9.ref, Q9.dx, ground(Q9.dx, Q9.dz), Q9.dz) end
	end
	-- B22: a new team-1 bot created INSIDE the second single-stepped frame of the 9q hold (gui2 only; armed by
	-- 'chkora:9q:armcreate' after the 9q capture). The creation draws the synced RNG at the hold's landing frame (the
	-- id pool and the unit's slot in the active list, UnitHandler.cpp:197) and the new unit then draws it once per slow
	-- update like every live unit (Unit.cpp:595): from the landing frame on the stream's position is keyed to that
	-- frame. So NOTHING recorded after the hold on gui2 may depend on the stream's values (measured 25 Sep 2026: the
	-- landing skid of the removed transports' released cargo, positions and orientations of 94 units at S 360, differed
	-- between a landing at 272 and one at 268): the critters are frozen at 240, the transports are frozen, the cargo
	-- dies reclaimed in the frame of its release, no effect lives past the hold, fire is held.
	if Q9.armedCreate then
		Q9.armedCreate = false
		local bid = defID(ROLES.bots[1])
		if bid then Q9.created = Spring.CreateUnit(bid, Q9.ex, ground(Q9.ex, Q9.ez), Q9.ez, 0, 1, false, false) end
		-- 26 Sep 2026 (F10 / B22): a WRECK created in the same stepped frame, 100 north of E (anchor G; comment 6: 'New units and
		-- wrecks can briefly draw collapsed or toward the map origin'); a feature draws no synced random number at its creation
		-- (Feature.cpp: only a fire's timer, :682)
		local wdef = FeatureDefNames and FeatureDefNames['armpw_dead']
		if wdef then Q9.wreck = Spring.CreateFeature(wdef.id, Q9.ex, ground(Q9.ex, Q9.ez - 40), Q9.ez - 40, 0) end   -- (40 north: 100 projected above the measured square)
	end
	-- B15 / N04 (25 Sep 2026): the '9r' unit killed reclaimed INSIDE the third single-stepped frame of the 9q hold (gui2;
	-- armed by 'chkora:9q:armkill' after the 9r capture): dead at once (Unit.cpp:493, no explosion, no wreck) and deleted
	-- by the unit handler's next Update, one step later (UnitHandler.cpp:442, :265, :292). The unsynced half moves the
	-- camera away and back between the two steps, then captures 'n04'.
	if Q9.armedKill then
		Q9.armedKill = false
		if Q9.created and Spring.ValidUnitID(Q9.created) then Spring.DestroyUnit(Q9.created, false, true) end
	end

	if f == 2 then phase(f, 'globallos', function()
		-- F2 + T-fix-5: OFF for the two live allyteams so LOS/radar is a live
		-- signal instead of an all-true constant; ON for allyteam 2.
		Spring.SetGlobalLos(0, false)
		Spring.SetGlobalLos(1, false)
		Spring.SetGlobalLos(2, true)
	end) end

	if f == 30 then phase(f, 'spawn', function()
		for si = 1, 2 do
			spawnRole('bots',     si, 60)
			spawnRole('vehicles', si, 40)
			spawnRole('aa',       si, 10)
			spawnRole('hovers',   si, 12)
			spawnRole('builders', si, 8)
			spawnRole('radar',    si, 2)
			spawnRole('jammer',   si, 2)
			spawnRole('beam',     si, 6)
			spawnRole('shield',   si, 2)
			spawnRole('transport',si, 3)
			spawnRole('commander',si, 1)
			spawnRole('bombers',  si, 8)   -- D5: v3's first run never spawned these,
			                               -- so UnitEnteredAir was 0 and D5 was dead
			spawnRole('lus',      si, 8)   -- G4
			-- A7/C5: two resurrectors per side, spawned forward so the combat wrecks
			-- between the armies are within reach at f=450 (speed 78).
			spawnRole('rez',      si, 2, (si == 1) and 2400 or 3800, (si == 1) and 2600 or 4000, 1200, 1400)

		end
		-- one commander per extra team, parked out of the way of the battle
		for i, t in ipairs(EXTRA_TEAMS) do
			local nm = (t % 2 == 0) and 'armcom' or 'corcom'
			local did = defID(nm)
			if did then
				local sx = SIDE3.x0 + 50 + ((i - 1) % 3) * 220
				local sz = SIDE3.z0 + 50 + math.floor((i - 1) / 3) * 110
				local u = Spring.CreateUnit(did, sx, 0, sz, 0, t)
				if u then spawned.extracom = spawned.extracom or {}; spawned.extracom[#spawned.extracom + 1] = u end
			end
		end
		spawnRole('ships',  1, 6, 2400, 3200, 3600, 4200, SIDES[1].team)
		spawnRole('ships',  2, 6, 3600, 4400, 3600, 4200, SIDES[2].team)
		spawnRole('subs',   1, 4, 2400, 3200, 4300, 4700, SIDES[1].team)
		spawnRole('subs',   2, 4, 3600, 4400, 4300, 4700, SIDES[2].team)
		spawnRole('amphib', 1, 6, 2400, 3000, 3200, 3600, SIDES[1].team)
		spawnRole('amphib', 2, 6, 3800, 4400, 3200, 3600, SIDES[2].team)
		-- team 2: BARb's force (H2/H3/W22 are all about AI death, and this team
		-- dies at f=850)
		-- F1b: seismic detectors are BUILDINGS and were being placed by the army
		-- scatter, where Spring.CreateUnit fails silently on occupied ground - the
		-- same failure that made C2 dead. armsd/corsd are the only units in stock
		-- BAR with a seismicdistance, and UnitSeismicPing is delivered only to an
		-- allyteam for which losHandler->InSeismicDistance holds (Unit.cpp:1497).
		for si = 1, 2 do
			local sid = defID(ROLES.seismic[si])
			if sid then
				local sx = (si == 1) and 1700 or 4700
				local u = Spring.CreateUnit(sid, sx, ground(sx, 1000), 1000, 0, SIDES[si].team)
				if u then
					spawned.seismic = spawned.seismic or {}
					spawned.seismic[#spawned.seismic + 1] = u
					sideOf[u] = si
				end
			end
		end

		-- C2: explicit, CLEAR positions. Inside the army scatter the factory competed
		-- for ground with 200+ units and Spring.CreateUnit could fail silently, so no
		-- factory ever existed and UnitFromFactory could not fire - while the spawn
		-- phase still reported ok.
		for si = 1, 2 do
			local fid = defID(ROLES.factory[si])
			if fid then
				local fx = (si == 1) and 1400 or 5000
				local u = Spring.CreateUnit(fid, fx, ground(fx, 700), 700, 0, SIDES[si].team)
				if u then
					spawned.factory = spawned.factory or {}
					spawned.factory[#spawned.factory + 1] = u
					sideOf[u] = si
				end
			end
		end
		spawnRole('bots',     3, 16, SIDE3.x0, SIDE3.x1, SIDE3.z0, SIDE3.z1, SIDE3.team)
		spawnRole('vehicles', 3, 10, SIDE3.x0, SIDE3.x1, SIDE3.z0, SIDE3.z1, SIDE3.team)
		local silo, anti = defID('corsilo'), defID('armamd')
		if silo then
			local u = Spring.CreateUnit(silo, 4800, ground(4800, 900), 900, 0, SIDES[2].team)
			if u then Spring.SetUnitStockpile(u, 2); spawned.silo = { u } end
			-- E3: a SECOND silo that keeps its ammo and its life. silo[1] is stripped
			-- at f=310 and killed at f=330 for E4; corsilo.bos OpenSilo turns the doors
			-- for 8.5 s under wait-for-turn before AimWeapon1 can return 1, so a shot
			-- needs the silo alive with ammo for 255+ frames after its order. It stands
			-- on LAND at (1920,5760) (grid cell y=330): measured at (4400,900), y -74,
			-- CWeapon::TestTarget refused every ground target - a launcher under water
			-- may not target a point in water without waterweapon (Weapon.cpp:1076-1083),
			-- the engine's own GetUnitWeaponTestTarget read false while TestRange and
			-- HaveFreeLineOfFire read true.
			local u2 = Spring.CreateUnit(silo, 1920, ground(1920, 5760), 5760, 0, SIDES[2].team)
			if u2 and spawned.silo then Spring.SetUnitStockpile(u2, 2); spawned.silo[2] = u2 end
		end
		if anti then
			-- E3 (2 Sep 2026): the anti stands on LAND at (384,1920) (heightmap grid cell
			-- y=321). At the old (1600,900) it sat at y about -85, and CWeapon::CanFire refuses
			-- any weapon whose aim point is at or below water level (Weapon.cpp:445-447).
			local u = Spring.CreateUnit(anti, 384, ground(384, 1920), 1920, 0, SIDES[1].team)
			if u then Spring.SetUnitStockpile(u, 2); spawned.anti = { u } end
		end
	end) end

	-- fault 2.4: SIDES[si].tx IS already the enemy centre.  v2 applied the
	-- "other side" indirection a second time, so each army attacked its own base
	-- and the two forces never met.
	if f == 90 then phase(f, 'fight', function()
		for si = 1, 2 do
			local s = SIDES[si]
			for _, role in ipairs({ 'bots', 'vehicles', 'hovers', 'amphib', 'bombers', 'lus' }) do
				orderRole(role, si, CMD.FIGHT, { s.tx, 0, s.tz })
			end
			orderRole('ships', si, CMD.FIGHT, { 3200, 0, 4000 })
			orderRole('subs',  si, CMD.FIGHT, { 3200, 0, 4500 })
		end
		orderRole('bots',     3, CMD.FIGHT, { SIDE3.tx, 0, SIDE3.tz })
		orderRole('vehicles', 3, CMD.FIGHT, { SIDE3.tx, 0, SIDE3.tz })
	end) end

	-- A2 / OC-W2a / lua-journal#2: created and destroyed in the SAME frame
	if f == 150 then phase(f, 'burst', function()
		local id = defID('armpw'); if not id then return end
		local made = {}
		for i = 1, 200 do
			local x = 3000 + (i % 20) * 24
			local z = 1300 + math.floor(i / 20) * 24
			local u = Spring.CreateUnit(id, x, ground(x, z), z, 0, SIDES[1].team)
			if u then made[#made + 1] = u end
		end
		for i = 1, #made, 2 do Spring.DestroyUnit(made[i], false, false) end
	end) end

	-- REPEATING churn, added after engine-counter-gate.py and race-detection-floor.py showed
	-- the death/creation/LOS clusters sitting at 58-84% detection for a 1-in-1000 race:
	--   W5 UnitDestroyed 1808/check, W16 UnitCreated 1732, W12/W13 LOS 1748, W14 868.
	-- Those are EV labels, one record per event, so the count IS the operation count and the
	-- shortfall is real rather than an artefact of the probe. Units are spawned across two
	-- bands so they cross allyteam LOS/radar edges on the way in and out, which drives the
	-- LOS quartet as well as the create/destroy pair.
	-- Cadence 30 -> 15 after race-detection-floor.py put W14 at 85.5% for a 1-in-1000 race.
	-- W14 counts UnitEnteredLos + UnitLeftRadar. The radar-exit half is the bottleneck (51/leg
	-- against 438 entries) and cannot be raised cheaply: units die inside radar coverage, and
	-- ChangeTeam zeroes losStatus[at] by direct assignment before recalculating, so it fires
	-- no Left event. Doubling the churn lifts the ENTRY half instead, which W14 also counts.
	if f >= 200 and f <= 1700 and f % 15 == 0 then phase(f, 'churn', function()
		local id = defID('armpw'); if not id then return end
		local made = {}
		for i = 1, 40 do
			local band = (i % 2 == 0) and 1300 or 2600
			local x = 2600 + (i % 20) * 28
			local z = band + math.floor(i / 20) * 28
			local u = Spring.CreateUnit(id, x, ground(x, z), z, 0, SIDES[1 + (i % 2)].team)
			if u then made[#made + 1] = u end
		end
		for i = 1, #made do Spring.DestroyUnit(made[i], false, false) end
	end) end

	-- UT-C1: transfer OUT of the pinned player's team + same-frame destroy
	if f == 180 then phase(f, 'transfer-out', function()
		local k = 0
		for _, u in ipairs(spawned.bots or {}) do
			if Spring.ValidUnitID(u) and sideOf[u] == 1 then
				k = k + 1
				if k <= 6 then
					Spring.TransferUnit(u, SIDES[2].team, false)
					if k <= 3 then Spring.DestroyUnit(u, false, true, nil, true) end
				end
			end
			if k >= 6 then break end
		end
	end) end

	-- fault 2.3a: UnitGiven routes on the RECEIVING allyteam (EventClient.h:79-81),
	-- so a transfer out of team 0 can never fire it.  This one transfers IN.
	if f == 210 then phase(f, 'transfer-in', function()
		local k = 0
		for _, u in ipairs(spawned.bots or {}) do
			if Spring.ValidUnitID(u) and sideOf[u] == 2 then
				Spring.TransferUnit(u, SIDES[1].team, true)
				k = k + 1
				if k >= 5 then break end
			end
		end
	end) end

	if f == 240 or f == 720 or f == 1080 then phase(f, 'sensors', function()
		-- commanders can actually cloak, so UnitCloaked has a chance to fire
		for _, u in ipairs(spawned.commander or {}) do
			if Spring.ValidUnitID(u) then Spring.SetUnitCloak(u, true) end
		end
		-- A seismic PING is only delivered to an allyteam that owns a seismic sensor
		-- in range (Unit.cpp:1496 InSeismicDistance). Give the radar units one - a
		-- uniform sensor-radius write over a whole role, not a bespoke probe.
		-- UnitSeismicPing is delivered per allyteam only where
		-- losHandler->InSeismicDistance(unit, allyTeam) holds (Unit.cpp:1496), so the
		-- ping has to originate INSIDE a detector's radius. Pinging scattered bots
		-- produced nothing; ping right at the detector instead.
		for _, sd in ipairs(spawned.seismic or {}) do
			if Spring.ValidUnitID(sd) then
				Spring.SetUnitSensorRadius(sd, 'seismic', 6000)
				local sx, _, sz = Spring.GetUnitPosition(sd)
				local near = sx and Spring.GetUnitsInCylinder(sx, sz, 900) or {}
				for i = 1, math.min(#near, 8) do
					if Spring.ValidUnitID(near[i]) then
						Spring.SetUnitSeismicSignature(near[i], 500)
						Spring.AddUnitSeismicPing(near[i], 500)
					end
				end
			end
		end
		local k = 0
		for _, u in ipairs(spawned.bots or {}) do
			if Spring.ValidUnitID(u) then
				k = k + 1
				if k % 7 == 0 then Spring.SetUnitCloak(u, true) end
				if k % 23 == 0 then Spring.SetUnitAlwaysVisible(u, true) end
				if k % 11 == 0 then Spring.SetUnitSonarStealth(u, true) end
				if k % 13 == 0 then Spring.SetUnitSensorRadius(u, 'radar', 600) end
				if k % 17 == 0 then Spring.AddUnitSeismicPing(u, 120) end
				if k > 120 then break end
			end
		end
	end) end

	if f == 270 then phase(f, 'transport-load', function()
		local bi, bots = 1, spawned.bots or {}
		for k, t in ipairs(spawned.transport or {}) do
			if Spring.ValidUnitID(t) then
				local cargo
				-- FIX (7 Sep 2026, found on snap-20260829 e.d193afdea c.5c8326417): sideOf[] is the side at spawn and
				-- is never updated, but the f=180 'transfer-out' phase hands the first six live side-1 bots to
				-- SIDES[2].team. A transferred bot that survives to f=270 still passes the sideOf test and was
				-- loaded as ENEMY cargo (bot 12437 on the snapshot: loaded at f=300, dead at f=300, the transport
				-- died empty at f=330 and UnitUnloaded never fired - ZERO LINES in the census). On the dev content
				-- every transferred survivor happened to die by f=240-270, so it never showed there. Cargo must be
				-- on the transport's LIVE team.
				while bi <= #bots do
					local b = bots[bi]; bi = bi + 1
					if Spring.ValidUnitID(b) and sideOf[b] == sideOf[t] and Spring.GetUnitTeam(b) == Spring.GetUnitTeam(t) then cargo = b; break end
				end
				if cargo then
					-- CMD.LOAD_UNITS only queues an order; the transport must then fly
					-- to the unit, which never completed inside the window (measured:
					-- UnitLoaded = 0). UnitAttach is frame-exact, so A6 actually fires.
					Spring.GiveOrderToUnit(t, CMD.LOAD_UNITS, { cargo }, 0)
					local cx, cy, cz = Spring.GetUnitPosition(cargo)
					if cx then Spring.SetUnitPosition(t, cx, cy + 40, cz) end
					local pl = Spring.GetUnitPieceList(t)
					-- 4th arg = force. Without it AttachUnit runs CanTransport plus the
					-- AllowUnitTransport callin (implemented by two stock gadgets), and
					-- the attach silently did nothing: UnitLoaded stayed 0 while the
					-- phase still reported ok.
					Spring.UnitAttach(t, cargo, (type(pl) == 'table' and #pl > 0) and 1 or 0, true)
					if k == 1 then Spring.SetUnitHealth(cargo, { paralyze = 1.0e6 }) end
				end
			end
		end
	end) end

	-- E3 (restored 2 Sep 2026 from HEAD, corrected): the shot comes from silo[2],
	-- which keeps ammo and life; the old order went to silo[1], which lost both
	-- within 30 frames. The silo's own script needs 8.5 s of door turn before
	-- AimWeapon1 returns 1 (corsilo.bos OpenSilo / AimWeapon1), so the shot
	-- leaves around f=560. Target (384,1152) is LAND (grid cell y=68), 768 from the
	-- anti at (384,1920) (armamd coverage 2000), 1112 from the armlab at (1400,700)
	-- and more than 960 (crblmssl areaofeffect 1920, stored halved - WeaponDef.cpp:71)
	-- from every side-1 static, so a missed shot touches no C2/E7 content.
	-- commandfire=true (corsilo.lua:101) does not refuse the order by itself:
	-- CWeapon::TestTarget rejects a manualfire mismatch only when
	-- unitDef->canManualFire (Weapon.cpp:1023), which defaults false
	-- (UnitDef.cpp:414) and corsilo does not set. Whether the shot leaves is
	-- what this content measures. The order carries the meta option: CommandAI.cpp:1760
	-- finishes an attack order on a manualfire weapon unless META_KEY is set (a
	-- first baseline without it left the order queued at every SD checkpoint and
	-- never fired); LuaUtils.cpp:1048 maps the Lua option 'meta' to META_KEY.
	if f == 300 then phase(f, 'nuke-launch', function()
		local s = spawned.silo and spawned.silo[2]
		if s and Spring.ValidUnitID(s) then
			Spring.GiveOrderToUnit(s, CMD.ATTACK, { 384, ground(384, 1152), 1152 }, { 'meta' })
		end
	end) end

	if f == 330 then phase(f, 'transport+silo-death+features', function()
		local tr = spawned.transport or {}
		if tr[1] and Spring.ValidUnitID(tr[1]) then Spring.DestroyUnit(tr[1], false, false) end
		local s = spawned.silo and spawned.silo[1]
		if s and Spring.ValidUnitID(s) then Spring.DestroyUnit(s, false, false) end
		-- A7 / L2 feature churn
		local fd = FeatureDefNames and FeatureDefNames['armpw_dead']
		if fd then
			for i = 1, 40 do
				local x, z = 2900 + i * 8, 2000
				Spring.CreateFeature(fd.id, x, ground(x, z), z, 0, SIDES[1].team)
			end
			-- A7 reclaim row (2 Sep 2026): 20 more corpses at x 3608-3760, z 2000 - 440+ from
			-- the f=660 com-blast at (2960..3160, 2150) and off the churn (x<=3132, z bands
			-- 1300/2600) and burst (x<=3456, z 1300-1516) grids, so nothing else touches them.
			for i = 1, 20 do
				local x, z = 3600 + i * 8, 2000
				Spring.CreateFeature(fd.id, x, ground(x, z), z, 0, SIDES[1].team)
			end
		end
		local feats = Spring.GetAllFeatures() or {}
		for i = 1, math.min(#feats, 20) do Spring.DestroyFeature(feats[i]) end
	end) end

	if f == 345 then phase(f, 'ally-change', function()
		Spring.SetAlly(0, 2, true)      -- B2: TeamChanged / ally relations mid-game
		Spring.SetAlly(2, 0, true)
	end) end

	-- C2 robustness (2 Sep 2026): the factory-group-inheritance signal was two
	-- GroupChanged deliveries in one EVNET block, and the D5/C7 content
	-- reshuffles erased it (the C2 broken build went exit-0 in the post-D5
	-- sweep). Re-queue another 8 births per factory at f=700 so inheritance
	-- windows keep occurring across a wide frame span and the signal survives
	-- content drift.
	if f == 700 then phase(f, 'factory-queue-2', function()
		for _, u in ipairs(spawned.factory or {}) do
			if Spring.ValidUnitID(u) then
				local bid = defID((sideOf[u] == 1) and 'armpw' or 'corak')
				if bid then
					for _ = 1, 8 do Spring.GiveOrderToUnit(u, -bid, {}, 0) end
				end
			end
		end
	end) end

	if f == 375 then phase(f, 'factory-queue', function()
		for _, u in ipairs(spawned.factory or {}) do
			if Spring.ValidUnitID(u) then
				-- each lab builds its OWN side's bot: armlab->armpw, corlab->corak
				local bid = defID((sideOf[u] == 1) and 'armpw' or 'corak')
				if bid then
					for _ = 1, 8 do Spring.GiveOrderToUnit(u, -bid, {}, 0) end
				end
			end
		end
	end) end

	if f == 310 then phase(f, 'stockpile-churn', function()
		-- E4: SetUnitStockpile at SPAWN does not raise StockpileChanged (measured 0).
		-- Adjusting it in-window does. This must run BEFORE the silo dies at f=330 -
		-- an earlier draft did it at f=390, i.e. 60 frames after the owner was gone,
		-- so it could never have fired.
		for _, key in ipairs({ 'silo', 'anti' }) do
			local u = spawned[key] and spawned[key][1]
			if u and Spring.ValidUnitID(u) then
				-- Spring.SetUnitStockpile writes numStockpiled directly
				-- (LuaSyncedCtrl.cpp:2449) and raises NOTHING. StockpileChanged is
				-- emitted only from CWeapon::Update when a queued build completes
				-- (Weapon.cpp:500/533), so E4 needs a real BUILD, not a setter.
				-- armamd's stockpiletime is 90, i.e. far past END_FRAME, so a queued
				-- build could never complete inside the run. The third arg of
				-- SetUnitStockpile sets buildPercent (LuaSyncedCtrl.cpp:2453), so the
				-- queued build lands within a frame and CWeapon::Update raises the
				-- callin for real.
				Spring.SetUnitStockpile(u, 0)
				Spring.GiveOrderToUnit(u, CMD.STOCKPILE, {}, 0)
				Spring.GiveOrderToUnit(u, CMD.STOCKPILE, {}, 0)
				Spring.SetUnitStockpile(u, 0, 0.99)
			end
		end
	end) end

	-- XP-1 (17 Sep 2026, code-review finding 1, "Incorrect queued callback arguments"): a callin whose push reads
	-- a live field must carry the field's value at the event. The anti's completion in the frame after the churn
	-- raises StockpileChanged(old 0, new 1) inside CWeapon::Update (Weapon.cpp:528-533) and the LuaUI push reads
	-- weapon->numStockpiled at push time (LuaHandle.cpp:2354). gadget:StockpileChanged (below) arms a second
	-- write to the same counter, and gadget:GameFramePost - after the unit updates, before the frame ends
	-- (Game.cpp:1798) - performs it: an engine that pushes at the event records (0, 1); one that pushes after the
	-- frame records the later count. The synced handler itself cannot do the write: it runs BEFORE the LuaUI
	-- push (event client order 100 against 2000), so both engines would read it. The count returns to 1 at
	-- f=340, a fixed-frame action 29 frames later, so the interception record at the nuke keeps its values;
	-- a mismatch pushed after the overwrite is already on record by then and nothing can erase it.
	-- WHAT THIS CATCHES: a push delivered after the overwrite. It does not sample every scheduling of a
	-- concurrent engine; the late repetition below ('xp-callin-reads', 24 more completions) raises the
	-- number of occurrences, as the checker does for every trigger whose catch is a matter of chance.
	if f == 340 then phase(f, 'stockpile-restore', function()
		local u = spawned.anti and spawned.anti[1]
		if u and Spring.ValidUnitID(u) then Spring.SetUnitStockpile(u, 1) end
	end) end

	-- XP-2 / XP-3 (17 Sep 2026, code-review findings 1-3: callback arguments read after the event; getters inside
	-- a queued callback served late or from a frame-start copy). Two Gaia armpw stand for three frames at an
	-- empty spot in the last seconds of the game (the L stream reads every team once team 0 is dead and the
	-- player spectates in full view: the baseline's L 4740 block lists teams 1 and 12 only). In ONE GameFrame: B's health and reload frame are written; A gains
	-- experience across a grade (UnitExperience is raised inside CUnit::AddExperience, Unit.cpp:1445-1449; BAR's
	-- unit_xp_range_bonus gadget sets the grade to 0.01); B's health and reload frame are written again and both
	-- units' height and collision volume change (GetUnitHeight and GetUnitCollisionVolumeData are the reads the
	-- reviewed port answers by a join); A gains experience again. The widget's UnitExperience handler records
	-- the callin's arguments and the getters on A and on B (chk_xpb names B) at each delivery: an engine that
	-- delivers at the event reads the first writes on the first delivery and the second writes on the second;
	-- one that delivers after the frame, or serves a frame-start row, reads something else. The units are
	-- created at 4741 and destroyed at 4795 (no wreck), so a delivery deferred by one frame still meets live
	-- objects and no checkpoint sees them (4741-4795 lie between the 4740 and 4800 checkpoints,
	-- after every other phase). LATE BY MEASUREMENT: a unit's creation draws from the synced random stream
	-- (CUnit::PostInit -> UpdatePosErrorParams, Unit.cpp:345/595), so at f=481 the same pair moved every later
	-- record (the S 540 block's positions and headings differed from the baseline; S 480 was identical).
	if f == 4741 then phase(f, 'xp-units', function()
		local pw, amd = defID('armpw'), defID('armamd')
		if not (pw and amd) then return end
		local gaia = Spring.GetGaiaTeamID()
		-- B24 (24 Sep 2026): sized to the floor for a catch that is a matter of chance (>= 95 % per check for a
		-- 1-in-1000 race: ~2996 operations per check, the four legs h1/h4/h32/gui counted as one check, so >= 749 per
		-- leg): eight subjects A1..A8 (16 UnitExperience deliveries per frame) and sixteen anti-nukes C1..C16 (16
		-- StockpileChanged deliveries per frame, every frame) over the 48 frames = 768 of each per leg. The spot is
		-- the same empty coastal strip (x 300-700, z 1380-1760: hm cells (0,1)/(0,2) of the 12288-elmo map are land at
		-- 46 and 322; the baseline's 4740 checkpoint lists no unit within x < 1600, 1000 < z < 2000).
		-- the late anti-nukes on Gaia too: they never fire, no nuke flies now. MEASURED 17 Sep 2026: team 1 holds
		-- 148 units at f=4741 with a unit limit of 0 (Spring.GetTeamMaxUnits), the engine's mark of a dead team,
		-- so CreateUnit on it returns nil (CUnitHandler::CanBuildUnit -> CTeam::AtUnitLimit).
		local b = Spring.CreateUnit(pw, 464, ground(464, 1500), 1500, 0, gaia)
		local A, C, Cset, ok = {}, {}, {}, b ~= nil
		for k = 1, 8 do
			local x = 300 + 50 * (k - 1)
			A[k] = Spring.CreateUnit(pw, x, ground(x, 1380), 1380, 0, gaia); ok = ok and A[k] ~= nil
		end
		for j = 1, 16 do
			local x, z = 300 + 80 * ((j - 1) % 6), 1600 + 80 * math.floor((j - 1) / 6)
			C[j] = Spring.CreateUnit(amd, x, ground(x, z), z, 0, gaia); ok = ok and C[j] ~= nil
			if C[j] then Cset[C[j]] = true end
		end
		-- [1] = A1, [2] = B, [3] = C1 as before; A, C and Cset carry the whole sets
		if ok then spawned.xp = { A[1], b, C[1], A = A, C = C, Cset = Cset } end
	end) end
	-- REPEATED, as every trigger whose catch is a matter of chance on a concurrent engine: 48 frames, each with the
	-- write-event-write sequence on the eight subjects and B (16 UnitExperience deliveries per frame, 768 per leg)
	-- and sixteen completions of the anti-nukes' builds followed by the GameFramePost overwrite (16 StockpileChanged
	-- deliveries per frame, 768 per leg; B24 sizing). The values written change with the frame so no delivery can
	-- be mistaken for another.
	if f >= 4742 and f <= 4789 then phase(f, 'xp-callin-reads', function()
		local a, b, c = spawned.xp and spawned.xp[1], spawned.xp and spawned.xp[2], spawned.xp and spawned.xp[3]
		if not (a and b and c and Spring.ValidUnitID(a) and Spring.ValidUnitID(b) and Spring.ValidUnitID(c)) then return end
		local A, C = spawned.xp.A, spawned.xp.C
		local i = f - 4741
		if i == 1 then
			Spring.SetGameRulesParam('chk_xpb', b)
			-- B23: the checker's own command description on B, edited before each event below (the widget reads its
			-- name and first param inside the delivery, next to GetUnitSelfDTime)
			Spring.InsertUnitCmdDesc(b, { id = 34567, type = CMDTYPE.ICON, name = 'chkxp', action = 'chkxp', tooltip = 'chk', params = { '0' } })
		end
		local ci = Spring.FindUnitCmdDesc(b, 34567)
		-- the first writes, before the first event
		Spring.SetUnitHealth(b, 100 + i)
		Spring.SetUnitWeaponState(b, 1, 'reloadState', f + 50 + i)
		-- B23: the self-destruct countdown on (0 -> selfDCountdown*2+1 at once, CommandAI.cpp:968-971; B's queue is
		-- empty and BAR's SELFD gadgets only count or log a Gaia unit's order) and the description's first edit; the
		-- countdown is back to 0 before the frame ends, so no SlowUpdate (Unit.cpp:1020) ever counts it down
		Spring.GiveOrderToUnit(b, CMD.SELFD, {}, 0)
		if ci then Spring.EditUnitCmdDesc(b, ci, { name = 'chkxp' .. (100 + i), params = { tostring(300 + i) } }) end
		for _, ak in ipairs(A) do Spring.AddUnitExperience(ak, 0.5) end   -- event 1 on each subject (the grade crosses on every add: 0.5 = 50 grades)
		-- the second writes, after the first event and before the frame ends
		Spring.SetUnitHealth(b, 200 + i)
		Spring.SetUnitWeaponState(b, 1, 'reloadState', f + 80 + i)
		Spring.GiveOrderToUnit(b, CMD.SELFD, {}, 0)   -- B23: the countdown off again (-> 0)
		if ci then Spring.EditUnitCmdDesc(b, ci, { name = 'chkxp' .. (200 + i), params = { tostring(400 + i) } }) end
		Spring.SetUnitRadiusAndHeight(b, nil, 60 + i)
		Spring.SetUnitCollisionVolumeData(b, 10 + i, 12, 13, 1, 2, 3, 0, 1, 1)
		for _, ak in ipairs(A) do
			Spring.SetUnitRadiusAndHeight(ak, nil, 40 + i)
			Spring.SetUnitCollisionVolumeData(ak, 20 + i, 22, 23, 4, 5, 6, 0, 1, 1)
		end
		for _, ak in ipairs(A) do Spring.AddUnitExperience(ak, 0.5) end   -- event 2 on each subject
		for _, cj in ipairs(C) do
			-- one stockpile cycle per anti-nuke per frame: a queued build completes in THIS frame's CWeapon::Update
			-- (buildPercent set to 1, which completes without a resource draw, Weapon.cpp:521-534) and raises
			-- StockpileChanged(0, 1); GameFramePost writes 3 on every unit that completed (B24: every frame, 16 units)
			Spring.GiveOrderToUnit(cj, CMD.STOCKPILE, {}, 0)
			Spring.SetUnitStockpile(cj, 0, 1)
		end
	end) end
	if f == 4790 then phase(f, 'xp-callin-reads-end', function() Spring.SetGameRulesParam('chk_xpb', nil) end) end
	-- Unit 8 idea 5 (the operator's rulings 46 and 52, 1-2 Oct 2026; the Unit 8 review): the area-damage / shield link.
	-- BAR's unit_area_timed_damage.lua sets GG.InTimedDamageArea[1] around each Spring.AddUnitDamage of a repeating area's
	-- tick and clears it after (lines 478-481); unit_shield_behaviour.lua reads it inside UnitPreDamaged (raised within
	-- that call, CUnit::DoDamage) and returns 0 damage for a unit covered by a shield of the area's 'suppressed' list,
	-- taken at the explosion through GG.Shields.GetCoveringShieldUnits (lines 336-338). This game loads no area weapon
	-- (Legion and raptor units are filtered by gamedata/unitdefs.lua:78-80), so the area gadget removes itself at
	-- Initialize and the oracle runs its steps (the operator's ruling 52): the weapon registered, the lists taken, the
	-- tick issued - each as that file does. Eight Gaia bots (armpw) on the flat beach x 1760-1832 / z 11376-11424 (the box
	-- pocket 1100+ to the east, the dragon's eyes 1400 to the south-west) under a Gaia shield generator (armgate at
	-- (1800, 11400), switched on: the shield gadget's UnitFinished covers the bots at once, its 30-frame tick enables the
	-- shield at 4800 before this gadget's GameFrame - layer -10 before 9999; no energy for a fresh shield) and one bot at
	-- (2500, 11400), 700 east - outside the shield's 550. At 4800, before the read: area A at the gate's foot over the
	-- eight (its list: the gate), area B at the lone bot (its list: none), one 30-damage tick of each. The covered bots
	-- keep their health, the lone one loses 30 ('areashield' and the bots' 'u' lines of S 4800); a damage callin run
	-- after the slot was cleared lets every tick land. Units only from 4797 (the slow-update slices, see 'box-gaia-late').
	if f == 4797 then phase(f, 'area-shield', function()
		local gaia = Spring.GetGaiaTeamID()
		local bid, gid = defID('armpw'), defID('armgate')
		if not (gaia and bid and gid) then return end
		spawned.areaBots = {}
		-- no sensors on the scene's units (a unit's sight can light a point of Gaia's LOS grid line, an existing line of the S
		-- block - the dragon's eyes did, run 20261002-031722; the idea is the damage, not the sight)
		local function noSensors(w) Spring.SetUnitSensorRadius(w, 'los', 0); Spring.SetUnitSensorRadius(w, 'airLos', 0); Spring.SetUnitSensorRadius(w, 'radar', 0) end
		local ids = { 31953, 31952, 31950, 31949, 31948, 31946, 31945, 31944, 31929 }   -- fixed ids never assigned in the game's baselines
		for k = 0, 7 do
			local x, z = 1760 + (k % 4) * 24, 11376 + math.floor(k / 4) * 48
			local u = Spring.CreateUnit(bid, x, ground(x, z), z, 0, gaia, false, false, ids[k + 1])
			if u then spawned.areaBots[#spawned.areaBots + 1] = u; noSensors(u) end
		end
		local gate = Spring.CreateUnit(gid, 1800, ground(1800, 11400), 11400, 0, gaia, false, false, 31942)
		if gate then Spring.GiveOrderToUnit(gate, CMD.ONOFF, { 1 }, 0); spawned.areaGate = gate; noSensors(gate) end
		local o = Spring.CreateUnit(bid, 2500, ground(2500, 11400), 11400, 0, gaia, false, false, ids[9])   -- outside the shield: area B's
		if o then spawned.areaBots[#spawned.areaBots + 1] = o; noSensors(o) end
	end) end
	if f == 4800 and spawned.areaGate then phase(f, 'area-shield-tick', function()
		local areaDamageTypes, inExplosion, shields = GG.EnvAreaWeapons, GG.InTimedDamageArea, GG.Shields
		if not (areaDamageTypes and inExplosion and shields and shields.GetCoveringShieldUnits) then spawned.areaWeapon = 'none'; return end
		-- (1) the area weapon, as getExplosionParams registers one (unit_area_timed_damage.lua:170-184; resistance 'none')
		local damageType = 'LuaAreaDamage_' .. 'none'
		local wid = areaDamageTypes[damageType]
		if not wid then
			local envDamageTypeMin = -1   -- the 'real' weaponDefIDs start at 0
			for _, index in pairs(Game.envDamageTypes) do if index < envDamageTypeMin then envDamageTypeMin = index end end
			wid = envDamageTypeMin - 1
			areaDamageTypes[damageType] = wid
			areaDamageTypes[wid] = damageType
			Game.envDamageTypes[damageType] = wid
		end
		spawned.areaWeapon = wid
		-- (2) the two areas, each with its shield list taken as addTimedExplosion takes it (:330-338): no attacker and no
		-- projectile, so allyTeam is nil; the elevation is the ground's (above the water plane here)
		local AREA_RANGE, AREA_DAMAGE = 150, 30
		local function newArea(px, pz)
			local elevation = math.max(Spring.GetGroundHeight(px, pz) or 0, Spring.GetWaterPlaneLevel and Spring.GetWaterPlaneLevel() or 0)
			local allyTeam = nil
			local blockingShields
			local units, count = shields.GetCoveringShieldUnits(px, elevation, pz, AREA_RANGE, allyTeam, true)
			if count and count > 0 then blockingShields = units end
			return { weapon = wid, owner = nil, x = px, y = elevation, z = pz, range = AREA_RANGE, damage = AREA_DAMAGE, suppressed = blockingShields }
		end
		local A, B = newArea(1800, 11400), newArea(2500, 11400)
		local function list(a) if not a.suppressed then return 'none' end local t = {} for i, v in ipairs(a.suppressed) do t[i] = v end sort(t) return concat(t, ',') end
		spawned.areaSupA, spawned.areaSupB = list(A), list(B)
		-- (3) one tick of each, as damageTargetsInAreas issues it (:476-481)
		local bots = spawned.areaBots
		for i, unitID in ipairs(bots) do
			local area = (i <= 8) and A or B
			if Spring.ValidUnitID(unitID) then
				inExplosion[1] = area
				Spring.AddUnitDamage(unitID, area.damage, nil, area.owner ~= unitID and area.owner or nil, area.weapon)
				inExplosion[1] = nil
			end
		end
	end) end
	-- Unit 8 idea 1 (the operator's rulings 46 and 48, 1-2 Oct 2026; ideaforunit8.txt item 1): an in-phase synced callin
	-- answered in its serial place. CUnit::AddBuildPower (Unit.cpp:2008-2018) checks the builder team's resources, raises
	-- AllowUnitBuildStep, then spends; BAR's tax gadget reads the team's resources inside that callin, refuses a step the
	-- team cannot afford with its tax and spends the tax, so each builder's step depends on what the earlier steps of the
	-- same frame spent (the builders step in creation order, CUnitHandler::UpdateUnits). The scene: four armsolar nanoframes
	-- (energy cost 0) and four armck on an empty flat stretch (x 1650-1950, z 7650 / 7710: 1375+ elmos from any unit of
	-- S 4740 / 4800 and 500+ from any map feature of any S block: the first cut, on the xp strip x 400-700 / z 1600, sat
	-- inside the floor scene's 400 transports and bots of 4797, and the second, at x 11100-11400 / z 6600, on twelve map
	-- features its placement removed - S 4800's 'f' lines), fixed ids
	-- never assigned in the game's baselines, each builder 60 elmos from its frame (in build range, armck 130: the repair
	-- order's SlowUpdate runs inside GiveOrderToUnit, CommandAI.cpp:1212, so the first steps are this frame's), builders
	-- 3 and 4 at build speed 60 (c = 0.75 C). The oracle's callin (taxCallin above) budgets Gaia's metal at 2.5 C in the
	-- frame's first callin and taxes at 0.4. Per frame on the base: builder 1 allowed (metal 1.1 C left), 2 refused by
	-- the callin (1.1 C < 1.4 C), 3 allowed (1.1 C >= 1.05 C; 0.05 C left), 4 refused by the engine before the callin.
	-- A callin answered against the frame's starting resources allows 2 (its tax lost, the engine's own spend fails)
	-- and then the engine refuses 3 (0.7 C < 0.75 C): the answers, the tax, Gaia's metal and frame 3's build progress
	-- all part ('taxstep' in the S block of 4800; the frames' 'u' lines). Frames 4797-4799 step; at 4800, before the
	-- read, the callin is removed, the speeds set to 0 and Gaia's metal restored to its value before the scene plus the
	-- incomes the first callins saw (float32 by float32, as the engine would have added them), so the 't 12' line keeps
	-- the reference's metal. Spends of 4771-4799 never reach the 't 12' income / expense fields of the 4800 read: the
	-- team's 30-frame reset runs at the end of 4800 (TeamHandler.cpp:140-151).
	-- 4798-4800: the previous frame's leftover read first (the frame's own value before anything), then the budget set
	-- for 4798 and 4799 (the leftover is below one step's cost, so without it the engine's own check would refuse every
	-- step before the callin); the frame's first callin reads what landed on top of it and sets it again (taxCallin)
	if f >= 4798 and f <= 4800 and tax then
		tax.atFrame[f] = Spring.GetTeamResources(tax.team, 'metal') or 0
		if f <= 4799 then Spring.SetTeamResource(tax.team, 'm', tax.budget) end
	end
	if f == 4797 then phase(f, 'tax-steps', function()
		local gaia = Spring.GetGaiaTeamID()
		local ck, solar = defID('armck'), defID('armsolar')
		if not (gaia and ck and solar) then return end
		local t = { team = gaia, set = {}, frames = {}, builders = {}, callins = 0, allowed = 0, refused = 0, taxPaid = 0,
		            seq = {}, incomes = {}, atFrame = {}, frame = nil, created = 0,
		            costFull = UnitDefs[solar].metalCost * (UnitDefs[ck].buildSpeed / 30) / UnitDefs[solar].buildTime }
		t.budget = f32(2.5 * t.costFull)   -- 2.5 C as the engine stores it
		t.atFrame[f] = Spring.GetTeamResources(gaia, 'metal') or 0   -- before the scene: the value restored at 4800
		local ids = { 31941, 31940, 31939, 31938, 31936, 31934, 31932, 31931 }
		for k = 1, 4 do
			local x = 1650 + 100 * (k - 1)
			-- the builder first and the frame with it as its builderID: BAR's Prevent Lab Hax2 (unit_prevent_lab_hax2.lua) destroys at
			-- the next frame every unit created with health <= 1 and no live builder - a Spring.CreateUnit nanoframe starts at 0.1
			-- (MEASURED: the frames' UnitDestroyed at 4798, in that gadget's reverse queue order, runs 20261002-063211 / 065038 / 070857)
			local b = Spring.CreateUnit(ck, x, ground(x, 7710), 7710, 0, gaia, false, false, ids[4 + k])
			local u = b and Spring.CreateUnit(solar, x, ground(x, 7650), 7650, 0, gaia, true, false, ids[k], b)
			if u and b then
				t.frames[k], t.builders[k] = u, b
				t.set[b] = k
				t.created = t.created + 1
				-- no sensors (a builder's sight can light a point of Gaia's LOS grid line, an existing line; the idea is the step, not the sight)
				for _, w in ipairs({ u, b }) do Spring.SetUnitSensorRadius(w, 'los', 0); Spring.SetUnitSensorRadius(w, 'airLos', 0); Spring.SetUnitSensorRadius(w, 'radar', 0) end
			end
		end
		tax = t
		gadget.AllowUnitBuildStep = taxCallin
		gadgetHandler:UpdateCallIn('AllowUnitBuildStep')
		for k = 1, 4 do
			local u, b = t.frames[k], t.builders[k]
			if u and b then
				if k >= 3 then Spring.SetUnitBuildSpeed(b, 60) end
				Spring.GiveOrderToUnit(b, CMD.REPAIR, { u }, 0)
			end
		end
		Spring.SetTeamResource(gaia, 'm', t.budget)   -- this frame's budget (its steps run in the unit update, after this)
	end) end
	if f == 4800 and tax then phase(f, 'tax-steps-end', function()
		local t = tax
		gadget.AllowUnitBuildStep = nil
		gadgetHandler:UpdateCallIn('AllowUnitBuildStep')
		for _, b in ipairs(t.builders) do if Spring.ValidUnitID(b) then Spring.SetUnitBuildSpeed(b, 0) end end
		local v = t.atFrame[4797] or 0
		for _, inc in ipairs(t.incomes) do v = f32(v + inc) end
		t.restored = v
		Spring.SetTeamResource(t.team, 'm', v)
	end) end
	-- Unit 8 idea 2 (the operator's ruling 46, 1 Oct 2026; ideaforunit8.txt item 2): a synced Lua LOS listener present for
	-- part of the game. No synced gadget of BAR defines UnitEnteredLos / UnitLeftLos (dbg_unit_callins returns in synced
	-- code; gfx_unit_glass listens unsynced), so the synced LuaRules handle becomes an engine client of those events only
	-- here, for the game's last 20 frames (the globals defined and the engine told, as the UnitMoveFailed listener above):
	-- the B17/B20 scene of 4797-4798 then delivers hundreds of events per allyteam, counted per (frame, kind, allyteam) in
	-- the S block of 4800 ('losev'). A delivery moved to another frame moves the line.
	if f == 4780 then phase(f, 'los-listen', function()
		_G.UnitEnteredLos = losListener('in')
		_G.UnitLeftLos = losListener('out')
		if Script.UpdateCallIn then Script.UpdateCallIn('UnitEnteredLos'); Script.UpdateCallIn('UnitLeftLos') end
	end) end
	-- Unit 8 idea 3 (the operator's ruling 46, 1 Oct 2026; ideaforunit8.txt item 3): a def field edited by synced Lua inside
	-- a sim phase (editdefs on since 'late-switches', 4501) while units of that def are active. Eight Gaia dragon's eyes
	-- (armeyes: a cloaked sensor post, cloakcost 10 - BAR's cloak gadget charges 5 of Gaia's energy at each slow update, so
	-- the 't 12' energy moves by the scene's 40; the raptors' spectre of the first cut is a raptors-only def, not loaded
	-- here) on the flat beach x 1200-1480 / z 10000 (ground 27-28; the P13 scene 400+ to the south, the late jammer 900
	-- to the west) at half health (140 of 280), wanting to cloak. Created here they are the active list's tail, and the
	-- round's last slice (4799) slow-updates all eight in one frame, in index order: each slow update heals from
	-- unitDef->autoHeal (Unit.cpp:1099) and then raises AllowUnitCloak (:1103), where the oracle's answer (defeditCloak
	-- above, registered here, last in the list) toggles the def's autoHeal between 0 and 10 - eye k heals from the value
	-- eye k-1 left: 0, 10, 0, 10, ... The S block of 4800 carries the toggles, the value and the healths ('defedit') and
	-- the eyes' 'u' lines; a phase reading the def from a capture taken at its start heals all eight alike. Not earlier:
	-- units alive before 4797 shift every unit's slow-update slices from the next round on (MEASURED 2 Oct 2026 on the
	-- drag scene's teeth at 4700, run 20261002-014206: 91 existing S/SD lines of 4800 moved).
	if f == 4797 then phase(f, 'defedit-midphase', function()
		local gaia = Spring.GetGaiaTeamID()
		local sid = defID('armeyes')   -- the dragon's eye: cloaked from creation (initcloaked), cloakcost 10
		if not (gaia and sid) then return end
		spawned.defeditDef, spawned.defeditSpies, spawned.defeditSet, spawned.defeditToggles = sid, {}, {}, 0
		-- fixed ids never assigned in the game's baselines (the extractor's note): the pool's order stays as it was
		local ids = { 31987, 31986, 31985, 31984, 31983, 31982, 31981, 31980 }
		for k = 0, 7 do
			local x, z = 1200 + k * 40, 10000
			local u = Spring.CreateUnit(sid, x, ground(x, z), z, 0, gaia, false, false, ids[k + 1])
			if u then
				local _, mh = Spring.GetUnitHealth(u)
				Spring.SetUnitHealth(u, (mh or 280) * 0.5)
				Spring.SetUnitCloak(u, true)
				-- no sensors: the eye's sight (560) lit Gaia's LOS grid cell (0,6) in the S block of 4800 (run 20261002-031722),
				-- an existing line; the idea is the heal, not the sight (the sensor radii zeroed before the unit's first LOS update)
				Spring.SetUnitSensorRadius(u, 'los', 0); Spring.SetUnitSensorRadius(u, 'airLos', 0); Spring.SetUnitSensorRadius(u, 'radar', 0)
				spawned.defeditSpies[#spawned.defeditSpies + 1] = u; spawned.defeditSet[u] = true
			end
		end
		gadget.AllowUnitCloak = defeditCloak
		gadgetHandler:UpdateCallIn('AllowUnitCloak')
	end) end
	if f == 4800 and spawned.defeditSet then phase(f, 'defedit-end', function()
		gadget.AllowUnitCloak = nil
		gadgetHandler:UpdateCallIn('AllowUnitCloak')
	end) end
	if f == 4795 then phase(f, 'xp-units-gone', function()
		local all = {}
		if spawned.xp then
			all[#all + 1] = spawned.xp[2]
			for _, u in ipairs(spawned.xp.A or {}) do all[#all + 1] = u end
			for _, u in ipairs(spawned.xp.C or {}) do all[#all + 1] = u end
		end
		for _, u in ipairs(all) do
			if Spring.ValidUnitID(u) then Spring.DestroyUnit(u, false, true) end
		end
	end) end

	-- Review row 54 (30 Sep 2026, GetMetalExtraction): a Gaia metal extractor on metal square (25, 100) - elmos (400, 1600), the
	-- square 'metal-write' (4535) set to 7.5 - so the extraction the 'mm' column reads there changes once, at the S 4800
	-- checkpoint (0 in every earlier block of both games until now). After every scripted phase (the xp units were deleted
	-- at 4796), the ground left as it is (flattenGround = false). The unit's own depth (armmex 'extractsmetal' 0.001) is
	-- what the map registers and CMetalMap::GetMetalExtraction returns it as an int (MetalMap.cpp:127: 0), so the depth is
	-- set to 2 on the checker's own unit (Spring.SetUnitMetalExtraction -> ResetExtraction, SetExtractionRangeAndDepth,
	-- LuaSyncedCtrl.cpp:3165): the square reads 2 from this frame on (measured: 0 at S 4800 with the unit's own depth).
	-- Unit 8 idea 4, the flush-to-zero form (the operator's rulings 59, 63, 65 and 67 of 2-3 Oct 2026; ideaforunit8.txt
	-- item 4: 'denormal values in pool-run synced maths'). A ground unit braking its reverse speed to zero while it turns to
	-- drive forward meets the subnormal range in the engine's own braking code: CalcSpeedVectorExclGravity (BAR's modrules
	-- allowGroundUnitGravity = false) gives the new speed frontdir * (speed.w * revSign + deltaSpeed), and braking a
	-- reverse speed (GetDeltaSpeed: deltaSpeed = +currentSpeed) leaves only the difference between speed.w (|speed|) and
	-- currentSpeed (the projection on the turned front) - a residual ~4e-6 of the last one a frame - until the stored
	-- speed's squares are subnormal and SetSpeed's |speed| (WorldObject.h:54) holds a value a flushing thread makes 0. The
	-- unit's per-unit update runs on whichever thread takes it (for_mt's shared counter, ThreadPool.h:689), so a pool
	-- worker that flushes denormals stores a different speed there and the next frame's vector differs. MEASURED in h8's
	-- 6.1K-unit bench (tools\fp-trace2, run 20261003-041058): armsnipe 27378 at 466-473 and armck 13023 at 1256-1263 -
	-- the speed zeroed between frames (the engine's own OwnerMoved after a step that changed no position,
	-- GroundMoveType.cpp:578-585) while the move type kept currentSpeed, a deceleration for the turn putting the speed
	-- behind the front ('reversing', UpdateOwnerSpeed :675), then 6.4e-9 -> 2.75e-14 -> 1.19e-19 and 1.85e-6 -> 7.8e-12
	-- -> 3.3e-17 -> 1.4e-22 while turning, then forward again. The scene sets that up (ruling 67: the zeroing may be
	-- Spring.SetUnitVelocity(u, 0, 0, 0), as BAR's unit_attributes.lua does in normal games, :334-342): twelve Gaia armck
	-- (x 1700-2470 every 70, z 8300, facing south) ordered at 721 to a point 150 behind them and 40-100 to their left (a
	-- sharp turn), each pushed from behind by a Gaia armpw (12 north, ordered 300 south through it - the push keeps its
	-- position moving, else OwnerMoved zeroes a speed below cmp_eps, :745), and each armck's velocity zeroed at
	-- 723 + (k % 3) with no new order. MEASURED (fp-wplace trial runs 20261003-050127 h4 / 050404 h32): six of the twelve
	-- brake into the subnormal range at 726-727 (e.g. 2.7e-6 -> 1.2e-11 -> 4.9e-17 -> 2.1e-22, then 0.12 / 0.67 / 1.2),
	-- five of the six on a pool worker in each run. Second game only: created at 721, after its last checkpoint (720,
	-- CHECK_EVERY / DEEP_EVERY) and 39 frames before its END - a full check with the scene and no record read every block of
	-- every leg identical (run 20261003-050643-check); no frame added. Its own record: every armck's velocity (x, y, z,
	-- |speed|; hex float32) read at the start of each frame 723-736 (the state after the previous frame's updates), sent
	-- to the unsynced half each frame and written there as '#B FTZ 736' (same on h1 / h4 / h32 / gui: h1 runs every loop
	-- on the main thread). Sensors zeroed (the area-shield scene's rule); fixed ids never assigned in the baselines.
	if SECOND_GAME and f == 721 then phase(f, 'ftz-reverse-brake', function()
		local gaia = Spring.GetGaiaTeamID(); local cid, pid = defID('armck'), defID('armpw')
		if not (gaia and cid and pid) then return end
		spawned.ftz = {}
		for k = 0, 11 do
			local x, z = 1700 + k * 70, 8300
			local u = Spring.CreateUnit(cid, x, ground(x, z), z, 0, gaia, false, false, 31850 + k)
			local b = Spring.CreateUnit(pid, x, ground(x, z - 12), z - 12, 0, gaia, false, false, 31870 + k)
			for _, w in ipairs({ u, b }) do if w then Spring.SetUnitSensorRadius(w, 'los', 0); Spring.SetUnitSensorRadius(w, 'airLos', 0); Spring.SetUnitSensorRadius(w, 'radar', 0) end end
			if u then
				spawned.ftz[#spawned.ftz + 1] = { u = u, k = k }
				local tx, tz = x - (40 + 20 * (k % 4)), z - 150
				Spring.GiveOrderToUnit(u, CMD.MOVE, { tx, ground(tx, tz), tz }, 0)
			end
			if b then Spring.GiveOrderToUnit(b, CMD.MOVE, { x, ground(x, z + 300), z + 300 }, 0) end
		end
	end) end
	if SECOND_GAME and spawned.ftz and f >= 723 and f <= 736 then
		local lines = {}
		for _, r in ipairs(spawned.ftz) do
			if f == 723 + (r.k % 3) then Spring.SetUnitVelocity(r.u, 0, 0, 0) end
			local vx, vy, vz, w = Spring.GetUnitVelocity(r.u)
			lines[#lines + 1] = fmt('v %d %d %s %s %s %s', f, r.u, g(vx), g(vy), g(vz), g(w))
		end
		SendToUnsynced('chkFtz', f, concat(lines, '\n'))
	end
	if f == 4797 then phase(f, 'metal-extractor', function()
		local mid = defID('armmex')
		-- 2 Oct 2026: a fixed id (31990, never assigned in the game's baselines: the pool hands out ids in its own order and a
		-- unit created before this frame by a later scene would otherwise move this one's id and its S lines)
		if mid then spawned.lateMex = Spring.CreateUnit(mid, 400, ground(400, 1600), 1600, 0, Spring.GetGaiaTeamID(), false, false, 31990) end
		if spawned.lateMex then Spring.SetUnitMetalExtraction(spawned.lateMex, 2) end
	end) end
	-- B17 / B20 floors (review rows 70 and 73; the operator's ruling 33, 1 Oct 2026): a Gaia scene after the last phase
	-- (the extractor above runs first), created at 4797 and gone at 4798 so no checkpoint lists it (a unit killed two
	-- frames before a checkpoint is not listed; one killed the frame before is - the gui2 transport scene's note). The
	-- floor is summed over the legs that carry the record, as the XP scene's B24 sizing does - the operator's ruling 39 (1 Oct
	-- 2026, evening): over h1/h4/h32/gui alone, one check, so each of the four needs 749 or more (the counter run of 18:28 read
	-- 511 retirements and 502 unloads per leg with 500 teeth and 250 transports: 87.1 % / 86.6 %; 800 and 400 now).
	-- B17: 800 dragon's teeth (a building: leavesGhost by default, UnitDef.cpp:678) on team 1's static cluster of 61 units
	-- (x 7518-7840, z 1205-1497 at S 4800, every one at rest; the teeth's rows reach z 1642), their LOS state for allyteam 1 masked and set to 'seen
	-- before, not now'. Their reclaimed deaths leave a dead ghost each for allyteam 1 (UnitDrawerData.cpp
	-- UpdateUnitGhosts: PREVLOS without LOS or radar), and the next ghost pass retires every one at once - the site is in
	-- allyteam 1's LOS (UpdateGhostedBuildings -> RemoveDeadGhost, the single reference freed): 800 retirements per leg
	-- against 12, on the headless legs too (the passes run there: B17Pass 4830 on h1 in the counter run).
	-- B20: 400 transports each with a bot attached (the 'transport-load' pattern above: LOAD_UNITS then UnitAttach, 5e6
	-- health on the cargo, the transport frozen) on the empty coastal strip (x 300-684, z 1380-1620; the extractor sits at
	-- 400/1600), destroyed reclaimed with their cargo right after its release: 400 UnitUnloaded deliveries to each of the
	-- two unsynced handles per leg (gui2's 160 transports give 320 on gui2 alone).
	if f == 4797 then phase(f, 'floor-ghosts-unloads', function()
		local gaia = Spring.GetGaiaTeamID()
		local did, tid, cid = defID('armdrag'), defID(ROLES.transport[1]), defID(ROLES.bots[1])
		if not (did and tid and cid) then return end
		spawned.floorGhosts, spawned.floorTransports = {}, {}
		for k = 0, 799 do
			local x, z = 7540 + (k % 25) * 12, 1270 + math.floor(k / 25) * 12
			local u = Spring.CreateUnit(did, x, ground(x, z), z, 0, gaia, false, false)
			if u then
				Spring.SetUnitLosMask(u, 1, { los = true, radar = true, prevLos = true, contRadar = true })
				Spring.SetUnitLosState(u, 1, { los = false, radar = false, prevLos = true, contRadar = false })
				spawned.floorGhosts[#spawned.floorGhosts + 1] = u
			end
		end
		for k = 0, 399 do
			local x, z = 300 + (k % 25) * 16, 1380 + math.floor(k / 25) * 16
			local c = Spring.CreateUnit(cid, x, ground(x, z), z, 0, gaia, false, false)
			local t = Spring.CreateUnit(tid, x, ground(x, z) + 40, z, 0, gaia, false, false)
			if c and t then
				Spring.SetUnitMaxHealth(c, 5000000); Spring.SetUnitHealth(c, 5000000)
				Spring.GiveOrderToUnit(t, CMD.LOAD_UNITS, { c }, 0)
				local pl = Spring.GetUnitPieceList(t)
				Spring.UnitAttach(t, c, (type(pl) == 'table' and #pl > 0) and 1 or 0, true)
				Spring.MoveCtrl.Enable(t)
				spawned.floorTransports[#spawned.floorTransports + 1] = t
			end
		end
	end) end
	if f == 4798 then phase(f, 'floor-ghosts-unloads-gone', function()
		for _, u in ipairs(spawned.floorGhosts or {}) do
			if Spring.ValidUnitID(u) then Spring.DestroyUnit(u, false, true) end
		end
		for _, t in ipairs(spawned.floorTransports or {}) do
			if Spring.ValidUnitID(t) then
				local cargo = Spring.GetUnitIsTransporting(t) or {}
				Spring.DestroyUnit(t, false, true)
				for _, c in ipairs(cargo) do
					if Spring.ValidUnitID(c) then Spring.DestroyUnit(c, false, true) end
				end
			end
		end
	end) end
	-- N05 drag-select (review row 24; the operator's rulings 38 and 50, 1-2 Oct 2026): six Gaia dragon's teeth in the N2-016 pocket
	-- (the same six spots around (3072, 10900)) created at 4797 after this frame's other creations (the extractor and the
	-- floor scene above: code order), two of them deleted at 4799 - one inside each of the gui leg's two drags ((2912,10780)
	-- the first, (2912,11020) the fourth) - and the gui leg's second box job over the pocket at the END hold
	-- (chk3_oracle_ui.lua runBoxLate, '#B GUIPERLEG boxlate': boxC / boxD with the raw companions). The base's drags list
	-- the survivors; a box selection that still answers a retired unit lists the dead two as well. The four survivors are
	-- the only live units this scene adds to S 4800 (the two dead are still listed there: the 4800 read runs before that
	-- frame's unit update deletes them; the hold's drags come after it); nothing is created after them. Why so late:
	-- MEASURED 2 Oct 2026 (run 20261002-014206, the teeth at 4700): four live teeth over 100 frames moved 91 existing
	-- S/SD lines of 4800 - the slow-update slices (CUnitHandler::SlowUpdateUnits: size/16 + 1 units a frame) shift for
	-- every unit from the next round on (23 critters' piece animations, team 1's 30-frame income / expense sums) - so a
	-- scene's units may exist only from 4797: the round's last slices, the list's tail, the late scenes' own units.
	if f == 4797 then phase(f, 'box-gaia-late', function()
		local team = Spring.GetGaiaTeamID()
		local sid = UnitDefNames.armdrag and UnitDefNames.armdrag.id   -- dragon's teeth: no production, so Gaia's resources (the 't 12' line) stay as they are
		if team and sid then
			spawned.boxLate = {}
			local ids = { 31998, 31996, 31995, 31994, 31993, 31991 }   -- fixed ids never assigned in the game's baselines (the extractor's note)
			for k, d in ipairs({ { -160, -120 }, { 0, -120 }, { 160, -120 }, { -160, 120 }, { 0, 120 }, { 160, 120 } }) do
				local x, z = 3072 + d[1], 10900 + d[2]
				local u = Spring.CreateUnit(sid, x, ground(x, z), z, 0, team, false, false, ids[k])
				if u then spawned.boxLate[#spawned.boxLate + 1] = u end
			end
		end
	end) end
	if f == 4799 then phase(f, 'box-gaia-late-dies', function()
		local g = spawned.boxLate or {}
		for _, k in ipairs({ 1, 4 }) do
			if g[k] and Spring.ValidUnitID(g[k]) then Spring.DestroyUnit(g[k], false, true) end
		end
	end) end
	-- Unit 8 idea 6 (the operator's ruling 46, 1 Oct 2026; the research report's C30): P13's line-of-fire shortcut adds a
	-- unit's midpoint offset and its collision volume's offset before translating, where the engine translates twice
	-- (CollisionHandler.cpp Intersect: Translate(relMidPos) then Translate(offsets), float32 each). A large pair of opposite
	-- offsets parts the two: on the flat beach (x 984-1008, z 9300-9620, ground 27-28; no unit within 800, the late jammer
	-- at (384, 10368)) a Gaia dragon's tooth at (1000, 9450) gets relMidPos.x = 2^28 and a box volume (half-widths 4) with
	-- offset (-2^28, 30, 0): the engine's centre is (992, ground + 30, 9450) - 1000 + 2^28 is 2^28 + 992 in float32 (the
	-- spacing there is 32) and the second translation brings 992 back - while the shortcut's is 1000. A Gaia laser turret
	-- (armllt: no accuracy or spray, so its line-of-fire test is the ray scan; friendlies avoided) stands at (992, 9250); the
	-- S block of 4800 reads its line of fire from (992, y, 9300) to (992, y, 9600) with y = ground + 30 ('lof', projectSynced).
	-- Gaia keeps its unit limit; after every phase, isolated; the build P13-line-of-fire-prefilter-combined-offsets.
	if f == 4797 then phase(f, 'p13-lof', function()
		local gaia = Spring.GetGaiaTeamID()
		local bid, sid = defID('armdrag'), defID('armllt')
		if not (gaia and bid and sid) then return end
		local gy = ground(1000, 9450)
		spawned.p13Y = gy + 30
		local b = Spring.CreateUnit(bid, 1000, gy, 9450, 0, gaia, false, false, 31989)
		if b then
			Spring.SetUnitMidAndAimPos(b, 268435456, 0, 0, 0, 0, 0, true)
			Spring.SetUnitCollisionVolumeData(b, 8, 8, 8, -268435456, 30, 0, 2, 1, 0)
			spawned.p13Blocker = b
		end
		spawned.p13Shooter = Spring.CreateUnit(sid, 992, ground(992, 9250), 9250, 0, gaia, false, false, 31988)
	end) end

	if f == 405 then phase(f, 'lua-alloc-burst', function()
		-- G5: bounded synced-Lua memory streaming
		local t = {}
		for i = 1, 60000 do t[i] = { i, i + 1, i + 2 } end
		_G.chkBurst = nil
	end) end

	if f == 360 then phase(f, 'terraform', function()
		Spring.LevelHeightMap(2900, 1200, 3300, 1600, ground(3100, 1400) + 40)
		Spring.AdjustHeightMap(3000, 1300, 3200, 1500, -20)
	end) end

	-- fault 2.7: v2 latched after the first firing.  Re-armed on a schedule.
	if f >= 390 and f % 120 == 30 then mcArmed = true end

	if f == 420 or f == 480 then phase(f, 'waits', function()
		local k = 0
		for _, u in ipairs(spawned.vehicles or {}) do
			if Spring.ValidUnitID(u) and sideOf[u] == 1 then
				Spring.GiveOrderToUnit(u, CMD.WAIT, {}, 0); k = k + 1
				if k >= 12 then break end
			end
		end
	end) end

	-- W2 sampling: the staggered extra-team deaths
	-- O108: put orders in flight in team 2 one frame before it is killed at f=700.
	if f == 699 then phase(f, 'orders-in-flight', function()
		local n = 0
		for _, u in ipairs(Spring.GetTeamUnits(SIDE3.team) or {}) do
			if Spring.ValidUnitID(u) then
				Spring.GiveOrderToUnit(u, CMD.MOVE, { SIDE3.tx, 0, SIDE3.tz }, 0)
				Spring.GiveOrderToUnit(u, CMD.FIGHT, { SIDES[1].tx, 0, SIDES[1].tz }, CMD.OPT_SHIFT)
				n = n + 1; if n > 60 then break end
			end
		end
	end) end

	if EXTRA_KILL_AT[f] then phase(f, 'extra-teamdeath', function()
		Spring.KillTeam(EXTRA_KILL_AT[f])
	end) end

	-- W2 DEEPENING. TeamDied was the thinnest-sampled race in the set: 14 per leg, which
	-- catches a 1-in-1000 race 5.4% of the time. The old note said the ceiling was MAX_TEAMS
	-- because 'a team dies at most once per game'. That is false: CTeam::AddPlayer is the only
	-- site in the engine clearing isDead (Team.cpp:298), Spring.AssignPlayerToTeam reaches it,
	-- and one team can therefore be killed and revived indefinitely. Measured: 10 cycles gave
	-- 10 extra TeamDied on one team.
	-- Spring.KillTeam is not a synthetic shortcut - it is the ONLY way a team dies in a real
	-- game. CTeam::Died() has exactly two callers engine-wide (the shutdown sweep and
	-- Spring.KillTeam), and BAR's own game_end.lua kills teams through it.
	-- Three cycles per frame rather than a longer window: the window is bounded by the
	-- scheduled kills ending at f=1020, the cycle costs two synced Lua calls, and wall
	-- time was measured flat at one per frame (34.1s vs 33s baseline).
	-- gui2 EXCLUDED (27 Sep 2026): the gui2 leg quits at f=1040 (ChkQuitFrame), INSIDE this window. A quit takes effect
	-- only at the top of the engine's main loop (SpringApp.cpp:920): the 'quitforce' sent from the unsynced GameFrame at
	-- 1040 sets globalQuit (QuitActionExecutor, run from Spring.SendCommands), but ClientReadNet's message loop
	-- (NetCommands.cpp:269-278) never reads that flag - it stops only on its per-call budget, its wall limit or an empty
	-- queue - so the call that simulates frame 1040 can go on to 1041 before the loop ends. Every frame of this window
	-- delivers 'PlayerChanged 0' six times to the widget (each cycle: AddPlayer -> JoinTeam, Team.cpp / Player.cpp:144,
	-- then Died -> StartSpectating, Player.cpp:120), counted in the frameless per-leg '#B EVPERLEG all' block.
	-- Measured: the eighth paused check of the 26 Sep sequence (runs-v3/20260927-002504-check, the process suspended
	-- 2647 ms at console frame 1039) simulated 1041 after the quit and recorded 79 PlayerChanged lines against the pin's
	-- 73 (66 of them this window's 11 frames); the pin's baseline, its paused check and the sequence's runs 1-7 all
	-- ended at 1040. On every other leg that reaches the window it ends 3100+ frames before END, beyond any
	-- post-suspension burst (bounded by the server's lead plus its catch-up: see the widget's backstop note). Per-frame
	-- content must never straddle a leg's quit frame. rt and pl were already out: they have no team 11.
	if f >= 1030 and f <= 1689 and not PACE and not PL and not GUI2 then
		for _ = 1, 3 do
			Spring.AssignPlayerToTeam(0, 11)
			Spring.KillTeam(11)
		end
	end

	if f == 435 then phase(f, 'physstate', function()
		orderRole('amphib', 1, CMD.MOVE, { 3200, 0, 4400 })
		orderRole('amphib', 2, CMD.MOVE, { 3200, 0, 4400 })
		orderRole('bombers', 1, CMD.STOP, {})
	end) end

	if f == 450 then phase(f, 'area+build', function()
		-- A7 reclaim (corrected 2 Sep 2026): two builders per side are PLACED beside the
		-- x 3608-3760 / z 2000 corpse row (SetUnitPosition, as the com-blast phase does)
		-- and given an area reclaim over it. Measured before this: the box-spawned
		-- builders stand in water deeper than their maxwaterdepth (armck 25, y about -86)
		-- and never move, so the old area reclaim at (3200,1400) reclaimed nothing -
		-- reclaimLeft (now recorded in the f record) stayed 1.0 at every checkpoint.
		local slot = 0
		for si = 1, 2 do
			local n = 0
			for _, b in ipairs(spawned.builders or {}) do
				if sideOf[b] == si and Spring.ValidUnitID(b) and n < 2 then
					n = n + 1; slot = slot + 1
					Spring.SetUnitPosition(b, 3600 + slot * 40, 2040)
					Spring.GiveOrderToUnit(b, CMD.RECLAIM, { 3680, ground(3680, 2000), 2000, 200 }, 0)
				end
			end
		end
		-- A7/C5 (restored 2 Sep 2026, corrected): resurrect a REAL combat wreck with
		-- a resurrect-capable builder. A Lua-created corpse has no unit def -
		-- Spring.GetFeatureResurrect returns '' for it (LuaSyncedRead.cpp:7080-7088)
		-- - and armck/corck lack canresurrect; the 'rez' role has it. Each rez bot
		-- takes the nearest wreck whose resurrect name is non-empty.
		-- The rez bots are PLACED at x 3540, z 1444..1516: east of every f=150 burst corpse
		-- (x <= 3456, so nothing is crushed) and within reach of the persistent corpse at
		-- (3456,1492), off the churn grid whose creations crushed the first attempt's target.
		local k = 0
		for _, b in ipairs(spawned.rez or {}) do
			if Spring.ValidUnitID(b) then
				k = k + 1
				local bx, bz = 3540, 1516 - (k - 1) * 24
				Spring.SetUnitPosition(b, bx, bz)
				local best, bestd
				for _, fid in ipairs(Spring.GetAllFeatures() or {}) do
					local nm = Spring.GetFeatureResurrect(fid)
					if nm and nm ~= '' then
						local fx, _, fz = Spring.GetFeaturePosition(fid)
						local d = (fx - bx) ^ 2 + (fz - bz) ^ 2
						if not bestd or d < bestd then best, bestd = fid, d end
					end
				end
				if best then Spring.GiveOrderToUnit(b, CMD.RESURRECT, { best + Game.maxUnits }, 0) end
			end
		end
		-- C5: FIGHT re-issue mutates the front command in place
		orderRole('bots', 1, CMD.FIGHT, { SIDES[1].tx, 0, SIDES[1].tz })
	end) end

	-- E3: the launch is the f=300 'nuke-launch' phase above (silo[2]).
	if f == 520 then phase(f, 'shootdown', function()
		-- D5 (2 Sep 2026): no aircraft ever entered AIRCRAFT_CRASHING in content
		-- (three broken builds refusing the transition - at the COB opcode path,
		-- the Spring.SetUnitCrashing path, and CStrafeAirMoveType::SetState
		-- itself - each ran 1653 blocks identical; note BAR's
		-- unit_crashing_aircraft.lua sets BOTH engine paths, so single-path
		-- faults also mask each other). The gadget crashes a crashable aircraft
		-- on any lethal non-paralyzer hit, so deal one scripted lethal hit to a
		-- flying bomber per side: the crash spiral, the multi-second fall and
		-- the impact become recorded content.
		for si = 1, 2 do
			for _, u in ipairs(spawned.bombers or {}) do
				if Spring.ValidUnitID(u) and sideOf[u] == si then
					Spring.AddUnitDamage(u, 100000)
					break
				end
			end
		end
	end) end

	if f == 615 then phase(f, 'cob-drive', function()
		local k = 0
		for _, u in ipairs(spawned.bots or {}) do
			if Spring.ValidUnitID(u) then
				k = k + 1
				Spring.SetUnitCOBValue(u, 82, k % 97)   -- ACTIVATION-adjacent static
				if k > 60 then break end
			end
		end
	end) end

	-- MOVE-FAIL (2 Sep 2026, row 720): six side-2 bots, two placements (see below).
	-- Stunned or carried bots are skipped: the transport phase's carried bots came first
	-- in spawned.bots, stood stunned (u record flag 1 at S 600) and ignored the placement.
	-- Third try: from x 6600 the walkers were still at the water's edge (x 6050, y 0)
	-- at S 900 and the f=960 re-issue cut them off again (2.5 elmo/frame measured).
	-- and reaching its last valid waypoint sets pathingFailed (GroundMoveType.cpp:2299)
	-- -> Fail (:2489) -> eventHandler.UnitMoveFailed (:2501). Placed after f=600 so
	-- every delivery lies inside the broken builds' guarded window.
	-- Side 2 (team 1, alive to f=1260): a first try with side-1 bots had them still
	-- walking the partial path when team 0 died at f=1020 (measured: x 7192 -> 6560
	-- by S 900, gone at S 1200), so no failure was ever delivered.
	-- A second try from x 7100 was cut off too: the f=960 'recycle' FIGHT re-issue
	-- replaces every bot's queue, and from 7100 the walkers (x 7173 -> 6543 by S 900)
	-- had not reached the last valid waypoint by then.
	if f == 630 then phase(f, 'move-fail', function()
		local k = 0
		for _, u in ipairs(spawned.bots or {}) do
			if sideOf[u] == 2 and Spring.ValidUnitID(u) and k < 6 and not Spring.GetUnitIsStunned(u) and not Spring.GetUnitTransporter(u) then
				k = k + 1
				if k <= 3 then
					-- at the water's edge (x 6104-6152, height 10-30 at S 840/900 of the
					-- previous baseline), ordered into water 48 deep: the partial path ends
					-- at the depth-22 contour within a few dozen frames.
					Spring.SetUnitPosition(u, 6080 + k * 24, 3400)
					Spring.GiveOrderToUnit(u, CMD.MOVE, { 5760, ground(5760, 3400), 3400 }, 0)
				else
					-- IN water 48 deep (impassable start for BOT2), ordered ashore: a path
					-- request that returns 0 fails at once (GroundMoveType.cpp:2100).
					Spring.SetUnitPosition(u, 5500 + (k - 3) * 24, 3400)
					Spring.GiveOrderToUnit(u, CMD.MOVE, { 7000, ground(7000, 3400), 3400 }, 0)
				end
			end
		end
	end) end

	-- DECLOAK (4 Sep 2026, census housekeeping): UnitDecloaked was a declared record
	-- with zero lines - the f=240 'sensors' phase cloaks the commanders and nothing
	-- ever brings an enemy inside the 50-elmo cloak radius (armcom.lua:37
	-- mincloakdistance = 50; Unit.cpp:2518 decloaks on the closest enemy within
	-- decloakDistance, LOS not required - ModInfo.cpp:123). One side-2 bot is placed
	-- 30 elmos from each cloaked commander, after f=600 and before the f=660 blast
	-- removes the commanders, so the engine's own SlowUpdateCloak decloaks them.
	if f == 612 then phase(f, 'decloak', function()
		local enemies = {}
		for _, u in ipairs(spawned.bots or {}) do
			if sideOf[u] == 2 and Spring.ValidUnitID(u) and not Spring.GetUnitIsStunned(u) and not Spring.GetUnitTransporter(u) then enemies[#enemies + 1] = u end
		end
		local k = 0
		for _, c in ipairs(spawned.commander or {}) do
			if Spring.ValidUnitID(c) and Spring.GetUnitIsCloaked(c) and enemies[k + 1] then
				k = k + 1
				local x, _, z = Spring.GetUnitPosition(c)
				Spring.SetUnitPosition(enemies[k], x + 30, z)
			end
		end
	end) end

	if f == 660 then phase(f, 'com-blast', function()
		-- E7 (2 Sep 2026): the blast was recordably invisible where the
		-- commanders stood - a build suppressing large death explosions
		-- (damageAreaOfEffect > 600, commanderExplosion is 700) ran 1653
		-- blocks identical, and so did one stripping the selfd flag
		-- (armcom/corcom use the same commanderExplosion for explodeas and
		-- selfdestructas, so the flag is a no-op for them). Move each commander
		-- into the f=330 armpw_dead corpse row first: the blast's feature
		-- damage lands in the f records.
		-- Teleport BESIDE the row (z=2150), not onto it: a unit set down on the
		-- features crushes them, which killed 36 corpses identically in both a
		-- control and a blast-suppressed run (45 -> 9 in each). Beside the row
		-- only the blast itself reaches the corpses.
		local cx = 2960
		for _, u in ipairs(spawned.commander or {}) do
			if Spring.ValidUnitID(u) then
				Spring.SetUnitPosition(u, cx, 2150)
				cx = cx + 200
				Spring.DestroyUnit(u, true, false)
			end
		end
	end) end

	-- Cheats exist ONLY to unlock /DumpState.  Every cheat-sensitive stock branch
	-- is behind this line (cheat-impact.md).  Single transition, never toggled back.
	if f == CHEAT_FRAME then phase(f, 'cheats-on', function()
		Spring.SetCheatingEnabled(true)
	end) end

	if f == 850 then phase(f, 'team-death-1', function()
		Spring.KillTeam(SIDE3.team)
	end) end

	if f == 900 then phase(f, 'kill-selected', function()
		local units = Spring.GetTeamUnits(0) or {}
		-- A5 (2 Sep 2026): kill units the STANDING SELECTION holds. The unsynced
		-- churn's f=890 tick selected the slice starting at ((89 % 4) * 12) = 12,
		-- and its next reselect fires in the unsynced f=900 callin AFTER this
		-- synced kill - so these units die while selected. The slice is
		-- recomputed here from the same formula because synced code must not
		-- read unsynced selection state. Previously this killed units[1..12],
		-- which the selection did not hold at all.
		local start = (math.floor(890 / 10) % 4) * 12
		for i = 1, math.min(#units, 12) do
			local u = units[((start + i - 1) % #units) + 1]
			if u then Spring.DestroyUnit(u, false, false) end
		end
	end) end

	-- A4 / W23: recycle ids - kill N then immediately create N
	if f == 960 then phase(f, 'recycle', function()
		local units = Spring.GetTeamUnits(SIDES[1].team) or {}
		local killed = 0
		for i = 1, #units do
			if killed >= 30 then break end
			Spring.DestroyUnit(units[i], false, false); killed = killed + 1
		end
		spawnRole('bots', 1, 30)
		for si = 1, 2 do
			spawnRole('beam', si, 8)
			spawnRole('bots', si, 40)
			local s = SIDES[si]
			orderRole('bots', si, CMD.FIGHT, { s.tx, 0, s.tz })
		end
	end) end

	if f == 1080 then phase(f, 'weapon-state', function()
		local tgt
		for _, u in ipairs(spawned.bots or {}) do
			if Spring.ValidUnitID(u) and sideOf[u] == 2 then tgt = u; break end
		end
		local k = 0
		for _, u in ipairs(spawned.bots or {}) do
			if Spring.ValidUnitID(u) and sideOf[u] == 1 then
				k = k + 1
				Spring.SetUnitWeaponState(u, 1, 'reloadState', 0)
				if tgt then Spring.SetUnitTarget(u, tgt) end   -- E9: many -> one
				if k > 60 then break end
			end
		end
		-- sim-units#3 / W10: SetUnitWeaponState salvoLeft/nextSalvo writes. Side 1
		-- is team-dead by f=1080 (zero team-0 units at the S 1080 checkpoint), so
		-- the loop above reaches no writes; these land on live side-2 units. Base
		-- ticks UpdateSalvo at f+59: Shot runs, projectiles spawn, salvo drains
		-- into the f+60 S/U p records. corak beams die in 3 frames (beamtime 0.1),
		-- so the first shot lands one frame before the f+60 checkpoint, and the
		-- roster leads with corraid/corcrash cannon shells (weaponvelocity
		-- 225/650) that outlive a beam anyway.
		local k2 = 0
		for _, role in ipairs({ 'vehicles', 'aa', 'bots' }) do
			for _, u in ipairs(spawned[role] or {}) do
				if Spring.ValidUnitID(u) and sideOf[u] == 2 then
					k2 = k2 + 1
					Spring.SetUnitWeaponState(u, 1, 'salvoLeft', 2)
					Spring.SetUnitWeaponState(u, 1, 'nextSalvo', f + 59)
					if k2 > 80 then break end
				end
			end
			if k2 > 80 then break end
		end
	end) end

	-- C7 (2 Sep 2026): moved from f=1140 to f=1020. The default selfd countdown
	-- is ~5s (150 frames), so a wave at 1140 detonates ~1290 - AFTER the f=1250
	-- endgame KillTeam has already destroyed the vehicles. Measured: a broken
	-- build freezing selfDCountdown past f=600 ran 1653 blocks identical, i.e.
	-- the countdown never expired in control either. At 1020 the expiry lands
	-- ~1170, comfortably before the endgame kill.
	if f == 1020 then phase(f, 'selfd', function()
		-- C7 (2 Sep 2026, second fix): the roster vehicles die in combat (or are
		-- already dead) before any countdown can expire - a broken build freezing
		-- selfDCountdown past f=600 ran 1653 blocks identical against BOTH the
		-- f=1140 and f=1020 placements of this phase. Spawn 10 fresh side-2
		-- vehicles in the side-3 box (its teams are dead by ~f=360, the ground is
		-- clear of live units) and self-destruct THOSE: arming, expiry (~f=1180)
		-- and the blast all land in recorded content before the f=1250 endgame
		-- kill.
		local made = spawnRole('vehicles', 2, 10, 2900, 3500, 2450, 2750)
		local vs = spawned.vehicles or {}
		for i = #vs - made + 1, #vs do
			local u = vs[i]
			if u and Spring.ValidUnitID(u) then
				Spring.GiveOrderToUnit(u, CMD.SELFD, {}, 0)
			end
		end
	end) end

	-- fault 2.3b: game_end.lua:426 delays GameOver by (GG.maxDeathFrame or 250)+70.
	-- v2 killed the last team at f=2400 and wrote at f=2590, so GameOver landed
	-- AFTER the run quit and trigger J3 was never exercised at all.
	if f == 1250 then phase(f, 'endgame-kill', function()
		Spring.KillTeam(SIDES[2].team)
	end) end

	-- R1-012 (6 Sep 2026): a transportee dies WHILE LOADED, so CUnit::TransporteeKilled
	-- (rts/Sim/Units/Unit.cpp:833) runs on the base engine. A DEDICATED pair is used:
	-- one bot and one transport created at f=4560 for the GAIA team, attached with
	-- force (as the f=270 phase does), and the bot destroyed at f=4590 with
	-- reclaimed = true so its deletion lands this frame. Placed after every other
	-- scripted phase (the last is endgame-kill at f=1250) and away from all content,
	-- so no record before f=4560 can move. The first attempt killed transport 2's
	-- cargo at f=300; that unit's later life fed the collateral kinds of twelve
	-- existing broken builds, and it was withdrawn.
	-- WHY GAIA: every player team is dead by f=4560 (SIDES[2] by the f=1250
	-- KillTeam) and a dead team's unit limit is set to 0 (TeamHandler.cpp:233), so
	-- Spring.CreateUnit for it returns nil WITHOUT an error (CanBuildUnit,
	-- UnitHandler.cpp:498; LuaSyncedCtrl.cpp:1919) - measured: a first version using
	-- the lowest live unit's team created nothing. Gaia keeps its own limit
	-- (TeamHandler.cpp:75) and never dies.
	-- WHY THIS SPOT: the far corner is water (hm sample 256 = -83.9); the hm grid
	-- sample gx=0, gz=15 (index 16) is land at +576 and the same expression the hm
	-- line samples, so the pair stands on measured ground. flattenGround = false:
	-- the create must not deform the heightmap under it.
	-- N2-016 (7 Sep 2026, redone on the draw path): six stationary Gaia solars for the UI oracle's
	-- drag-box record ('#B GUIPERLEG box', chk3_oracle_ui.lua runBox), in a pocket that holds no unit
	-- at any checkpoint of the whole baseline and no map feature (measured 7 Sep 2026 over
	-- baseline-v3/h1-chk_results.txt: 512-elmo cells x 2560-3584, z 10240-11776; land, heights 163-276),
	-- created at f=960 - before the box camera of f=1000 and team 0's death (S 1020), after which the
	-- local player spectates with full select. Gaia never orders them and nothing paths through the
	-- pocket, so the units under the box are the same at every frame from 960 to END.
	if f == 960 then phase(f, 'box-gaia-group', function()
		local team = Spring.GetGaiaTeamID()
		local sid = UnitDefNames.armsolar and UnitDefNames.armsolar.id
		if team and sid then
			for _, d in ipairs({ { -160, -120 }, { 0, -120 }, { 160, -120 }, { -160, 120 }, { 0, 120 }, { 160, 120 } }) do
				local x, z = 3072 + d[1], 10900 + d[2]
				local u = Spring.CreateUnit(sid, x, ground(x, z), z, 0, team, false, false)
				if u then spawned.boxGroup = spawned.boxGroup or {}; spawned.boxGroup[#spawned.boxGroup + 1] = u end
			end
		end
	end) end

	-- Item 3 (16 Sep 2026): the gui2 leg's population change. BAR's minimap widget rescales EVERY icon from
	-- the unit count (gui_minimap.lua:224-233, 'minimap unitsize'), so 240 Gaia solars created between the
	-- three paused holds (f=101, f=126, f=206) are the healthy shrink transitions the records must hold before and
	-- after. Grid on the far-left land column (hm cells gx 0-1, gz 10-11: +151/+75/+260/+168), 64 elmos
	-- apart, gui2 only (the other legs never see chk_gui2).
	-- gui2 (16-17 Sep 2026): 16 normal units on team 2 (a team without a player or an AI is 'takeable' to the minimap
	-- widget and its icons blink on the wall clock) BEFORE the first hold, far south of everything, so every capture
	-- holds the same dots and the two populations shrink them.
	-- 18 Sep 2026: the start units (one per team, spawned at f=30, paralysed to f=90) are armed and fight from f=90 on:
	-- sampled UnitDamaged lines in every checkpoint block from 120, team 4's start unit kills team 6's at ~f=262 and the
	-- blast takes a Gaia unit, identical in every run (found by the wall time variance runs when the 9q hold moved to
	-- f=246: its landing window straddled that death and the player list had 9 or 8 rows). Their damage flashes are
	-- wall-clock tints (the note above) and had sat under every hold since 16 Sep. Hold fire for every unit, so the whole
	-- gui2 game is quiet and, in that note's words, the landing frame cannot matter.
	if f == 31 and GUI2 then phase(f, 'gui2-holdfire', function()
		for _, u in ipairs(Spring.GetAllUnits()) do Spring.GiveOrderToUnit(u, CMD.FIRE_STATE, { 0 }, 0) end
	end) end
	if f == 60 and GUI2 then phase(f, 'gui2-colour', function()
		local sidA = UnitDefNames.armpw and UnitDefNames.armpw.id       -- normal units (operator): row 1 armpw, row 2 armflash
		local sidB = UnitDefNames.armflash and UnitDefNames.armflash.id
		local sid = sidA
		Spring.SetGameRulesParam('chk_dotteam', 2)   -- the team whose dots the minimap record measures (the widget passes it on)
		if not sid then return end
		-- 16 per team on a 512-elmo grid (8 minimap pixels, so no two icons touch: at 64 elmos = 1 pixel the icons
		-- overdrew each other's interiors); team 2's grid is offset by 256 in both axes; x <= 1992, z 2200-3992
		-- 16 units on team 2 only, 2 rows x 8, 640 elmos (10 minimap pixels) apart so no two dots touch and each is its
		-- own blob in the record; on the right side of the map (x 6200-10680, z 2200 and 3224), 1700+ elmos from every
		-- commander (operator, 17 Sep 2026: away from the commanders)
		for i = 0, 15 do
			local x, z = 6200 + (i % 8) * 640, 2200 + math.floor(i / 8) * 1024
			Spring.CreateUnit((i < 8) and sidA or sidB, x, ground(x, z), z, 0, 2, false, false)
		end
	end) end

	-- the Gaia population, on the right side of the map (operator, 17 Sep 2026: away from the commanders): rows of 120
	-- armsolar at 48 elmos (x 6200-11912) from z=7700 southward (67 rows end at z 4532). Nothing of it stands within 900
	-- elmos of the 9q pair's area (x 320-384, z 8600-8700) or within 1300 of the team-2 rows (z 2200 and 3224). Grey
	-- (Gaia), so the colour record never counts it; its only role is the unit count.
	local function gui2Populate(first, count)
		local team = Spring.GetGaiaTeamID()
		local sid = UnitDefNames.armsolar and UnitDefNames.armsolar.id
		if not (team and sid) then return end
		for i = first, first + count - 1 do
			local x, z = 6200 + (i % 120) * 48, 7700 - math.floor(i / 120) * 48
			Spring.CreateUnit(sid, x, ground(x, z), z, 0, team, false, false)
		end
		Spring.Echo('chkpop gaia=' .. tostring(Spring.GetTeamUnitCount(team)) .. ' all=' .. tostring(#Spring.GetAllUnits()))
	end
	if f == 110 and GUI2 then phase(f, 'gui2-population', function() gui2Populate(0, GUI2_POP1) end) end
	if f == 170 and GUI2 then phase(f, 'gui2-population2', function() gui2Populate(GUI2_POP1, GUI2_POP2) end) end

	-- gui2 (16 Sep 2026): the same two MoveCtrl units before gui2's f=206 hold, where the 9q sequence
	-- runs a second time and the wrapper captures the held frame from outside. Team 1 (its red colour marks the
	-- model, so the capture's measure can find the two units on the sand); NullAI never orders them. gui2 only.
	-- B22 (24 Sep 2026, gui2): the map's critters (Gaia, defs 521/523/524, 30 of them moving at f=360) wander on the synced
	-- RNG; the '9r' unit created inside the 9q hold's stepped frame draws that RNG at the hold's landing frame (net-timed),
	-- and one critter's next decision then differed between two runs (S 360 'u'/'ori' of unit 20260, pin of 23:09). Frozen
	-- under MoveCtrl at f=240, before the hold: their later draws move nothing recorded. (25 Sep 2026: the stream's
	-- position after the hold is keyed to the landing frame by the created unit's own slow-update draws - see the
	-- creation block above - so every later consumer whose outcome is recorded had to go: the released cargo's skid.)
	-- B20 / N10 (25 Sep 2026, gui2): 160 loaded team-0 transports, destroyed four per frame from 306 to 345 (lowest
	-- ids first) while the widget keeps them selected and the cursor over the next to die (BAR's stock widgets on).
	-- Below the floor: 160 deaths on one leg is what its 360 frames carry.
	-- (25 Sep 2026: created at 180 and destroyed from 320, outside the 9q hold's landing window 246-305 (+2 steps) where
	-- the '9r' creation draws the synced RNG at a net-timed frame - measured: debris 'p' lines of S 360 differing)
	-- (25 Sep 2026: team 1, not team 0 - team 0 is dead on gui2 ('t 0' isDead 1) and its creations return nil; at 150,
	-- inside the first churn window, so their UnitFinished feeds the group-5 rule)
	-- (1 Oct 2026: at 122, not 150 - 150 sat inside the 'grown' hold's landing window (the pause sent at 126 lands behind the
	-- population wave's stall, 145-151 measured in nine runs, 185 at the latest), so the capture's team-1 minimap count
	-- depended on the landing: 'mm 1 2' at a landing of 151 against 'mm 1 1' at 145-150 - the wall-time variance run's
	-- second check, runs-v3/20261001-073446-check. 122 is inside the churn window (from 121) and before the pause is sent.)
	if f == 122 and GUI2 then phase(f, 'gui2-transports', function()
		local tid, cid = defID(ROLES.transport[1]), defID(ROLES.bots[1])
		if not (tid and cid) then return end
		spawned.gui2Transports = {}
		for k = 0, 159 do
			local x, z = 1200 + (k % 10) * 80, 8000 + math.floor(k / 10) * 80
			local c = Spring.CreateUnit(cid, x, ground(x, z), z, 0, 1, false, false)
			local t = Spring.CreateUnit(tid, x, ground(x, z) + 40, z, 0, 1, false, false)
			if c and t then
				-- the cargo outlives the engine's 1e6 damage at the transport's removal (Unit.cpp ReleaseTransportees:
				-- DoDamage(1e6) then KillUnit reclaimed): with ordinary health that damage is a NORMAL death - explosion,
				-- death script, pieces - whose effects lived into the 9q hold's window and differed between two plain runs
				-- (pin of 11:14, S 360 'p' lines owned by the removed cargo); at 5e6 health it dies reclaimed, no effects
				Spring.SetUnitMaxHealth(c, 5000000); Spring.SetUnitHealth(c, 5000000)
				Spring.GiveOrderToUnit(t, CMD.LOAD_UNITS, { c }, 0)
				local pl = Spring.GetUnitPieceList(t)
				Spring.UnitAttach(t, c, (type(pl) == 'table' and #pl > 0) and 1 or 0, true)
				-- frozen in place: a hovering air unit draws the synced random stream every frame, and the '9r' creation
				-- draws it once at a net-timed frame inside the 9q hold - measured 25 Sep 2026, the hovering transports' 'p',
				-- 'u', 'ori' lines of S 360 and the 9r view differed between two plain runs. (25 Sep 2026: the stream's
				-- position after the hold is NOT the same whatever the landing frame - the created unit's slow-update
				-- draws key it to that frame - so the removals below leave nothing whose landing is recorded.)
				Spring.MoveCtrl.Enable(t)
				spawned.gui2Transports[#spawned.gui2Transports + 1] = t
			end
		end
		table.sort(spawned.gui2Transports)
	end) end
	-- (25 Sep 2026: the destructions moved BEFORE the 9q hold, 190-229 - after the grown hold's latest landing (185) and
	-- before the 9q pause request (246): their explosions' random draws then precede the '9r' creation's draw at the
	-- hold's net-timed landing frame; measured with the destructions after the hold, every debris line differed between
	-- two plain runs, so the stream's position after that draw is not the same at 320 either)
	-- (25 Sep 2026, third placement: 320-359, after the 9q hold and its latest second step (307). Explosion-free removals
	-- draw no random stream, so the window after the hold is safe again; before the hold the removals sat a fraction of
	-- a second before the 9q capture and BAR's minimap widget, refreshing on its own clock, still drew some removed
	-- units' dots in one run and not the other: 'mm 1' 35 against 55 in the capture's measures)
	-- (25 Sep 2026, fourth placement: 319-358 and the released cargo dies in the frame of its release. The transport is
	-- an armatlas, releaseheld: at its removal the engine releases the cargo alive (Unit.cpp ReleaseTransportees, the
	-- else branch), flying and skidding, with a move order to its own spot, and its landing draws the synced random
	-- stream (GroundMoveType.cpp:1495 skidRotAccel) whose position is keyed to the hold's landing frame - measured: 94
	-- cargo units' 'u'/'ori' lines of S 360 differed between a landing at 272 and one at 268. A reclaimed kill of the
	-- cargo right after its UnitUnloaded removes the landing; the last removals at 358 so no killed unit is still
	-- listed, dead, in the S 360 block (a unit killed at 359 was).)
	if GUI2 and f >= 319 and f <= 358 and spawned.gui2Transports then
		for k = 1, 4 do
			local t = table.remove(spawned.gui2Transports, 1)
			-- reclaimed-style removal: no death explosion for the transport (Unit.cpp ForcedKillUnit returns before the
			-- explosion when reclaimed), so nothing long-lived draws the synced random stream into the 9q hold's landing
			-- window (measured 25 Sep 2026: the explosions' effect projectiles at S 360 differed between two plain runs)
			if t and Spring.ValidUnitID(t) then
				local cargo = Spring.GetUnitIsTransporting(t) or {}
				Spring.DestroyUnit(t, false, true)
				for _, c in ipairs(cargo) do
					if Spring.ValidUnitID(c) then Spring.DestroyUnit(c, false, true) end
				end
			end
		end
	end
	-- B12 / N01a (handover: "ordinary STOP then SELFD"): STOP then SELFD given to one unit in the same frame; the
	-- countdown starts at once (CommandAI.cpp:968-971) and the unit dies about 5 s later. Late, on Gaia, on the normal
	-- legs (never gui2: measured 25 Sep 2026, its death effects lived into the 9q hold's window where the '9r'
	-- creation draws the synced random stream at a net-timed frame, and one effect line differed between two plain
	-- runs). 'selfd <id> <countdown>' in the S blocks while it lives, -1 once gone.
	if f == 4300 then phase(f, 'stop-selfd', function()
		local cid = defID(ROLES.bots[1])
		if not cid then return end
		local u = Spring.CreateUnit(cid, 500, ground(500, 2300), 2300, 0, Spring.GetGaiaTeamID(), false, false)
		if u then
			Spring.GiveOrderToUnit(u, CMD.STOP, {}, 0)
			Spring.GiveOrderToUnit(u, CMD.SELFD, {}, 0)
			spawned.selfdUnit = u
		end
	end) end
	if f == 240 and GUI2 then phase(f, 'gui2-critters-freeze', function()
		for _, u in ipairs(Spring.GetTeamUnits(Spring.GetGaiaTeamID()) or {}) do
			local ud = UnitDefs[Spring.GetUnitDefID(u)]
			if ud and (ud.speed or 0) > 0 then Spring.MoveCtrl.Enable(u) end
		end
	end) end
	if f == 120 and GUI2 then phase(f, 'gui2-q9-units', function()
		local bid = defID(ROLES.bots[1])
		if bid then
			local t = Spring.CreateUnit(bid, Q9.ax, ground(Q9.ax, Q9.az), Q9.az, 0, 1, false, false)
			local r = Spring.CreateUnit(bid, Q9.cx, ground(Q9.cx, Q9.cz), Q9.cz, 0, 1, false, false)
			Q9.sref = Spring.CreateUnit(bid, Q9.fx, ground(Q9.fx, Q9.fz), Q9.fz, 0, 1, false, false)   -- B22: the '9r' reference
			if t and r then
				Spring.MoveCtrl.Enable(t)
				Spring.MoveCtrl.Enable(r)
				Q9.test, Q9.ref = t, r
				SendToUnsynced('chk9q', 'ids', t, r)
			end
		end
	end) end

	-- 9q (16 Sep 2026): two Gaia bots under MoveCtrl, created 171 frames before the paused window
	-- (unsynced half, f=2940-3001) so they are past their creation frame, stationary except the
	-- scripted moves. WHY GAIA / WHY HERE: the Q9 note at the top of the file.
	-- 18 Sep 2026: idea 2 ('previous transform saved at the wrong phase', the paused-move view record) runs on the gui2
	-- leg only ('gui2-q9-units' at f=120 and the gui2 paused window at f=246). Its main-game pair (created here at f=2830
	-- from 16 Sep 2026) and its paused window are gone from the normal legs: the pause lands on a net-timed frame and
	-- every synced record after the landing moves with it (measured: the sync checksums after a 3002 landing under
	-- sweep load; a moving Gaia unit's position at the END checkpoint after landings 5248 and 5249; the rejoining
	-- client missing a pause that landed at 5280, past its end frame). On gui2 nothing recorded follows the landing.

	if f == 4560 then phase(f, 'late-transport-pair', function()
		local team = Spring.GetGaiaTeamID()
		local tid, bid = defID(ROLES.transport[1]), defID(ROLES.bots[1])
		if team and tid and bid then
			local x, z = 0.5 * Game.mapSizeX / 16, 15.5 * Game.mapSizeZ / 16
			local b = Spring.CreateUnit(bid, x, ground(x, z), z, 0, team, false, false)
			local t = b and Spring.CreateUnit(tid, x, ground(x, z), z, 0, team, false, false)
			if b and t then
				Spring.SetUnitPosition(t, x, ground(x, z) + 40, z)
				local pl = Spring.GetUnitPieceList(t)
				Spring.UnitAttach(t, b, (type(pl) == 'table' and #pl > 0) and 1 or 0, true)
				spawned.latePair = { t = t, b = b }
			end
		end
	end) end

	-- N3-003 (7 Sep 2026): a unit whose activation flag is scripted. armjamt is
	-- activatewhenbuilt = true, onoffable = true, energyupkeep = 40 (units/.../armjamt.lua),
	-- so CUnit::Activate runs at its creation (FinishedBuilding, Unit.cpp:431) and the
	-- CMD.ONOFF orders below run Deactivate at f=4620 and Activate again at f=4680
	-- (CommandAI.cpp:895-899); the 'act' line in every S block carries the flag and
	-- the Gaia 't' line carries the upkeep it gates. Gaia holds 100000 energy (the 't 12'
	-- line), so no resource is set. WHY HERE: the earlier N3-003 attempt (broken-builds/
	-- N3-003-activate-skipped-odd-ids/FAILED-ATTEMPT.md) measured that nothing activates
	-- after f=600 on the stock content. Placed on the same measured land column as the
	-- pair (gx=0) one and a half grid rows nearer (gz=13, hm sample index 14 = +289.1),
	-- 1152 elmos from the pair: armjamt's radardistancejam is 500 and its sight radius is
	-- smaller than that, so it sees and jams nothing.
	if f == 4560 then phase(f, 'late-jammer', function()
		local team = Spring.GetGaiaTeamID()
		local jid = defID(ROLES.jammer[1])
		if team and jid then
			local x, z = 0.5 * Game.mapSizeX / 16, 13.5 * Game.mapSizeZ / 16
			local j = Spring.CreateUnit(jid, x, ground(x, z), z, 0, team, false, false)
			if j then spawned.lateJammer = j end
		end
	end) end

	if f == 4590 then phase(f, 'transportee-death', function()
		local p = spawned.latePair
		if p and Spring.ValidUnitID(p.b) then Spring.DestroyUnit(p.b, false, true) end
	end) end

	-- WHY THE TRANSPORT DIES TOO (measured, runs-v3/20260906-013411-quick and
	-- 20260906-013627-check): with only the bot's death the R1-012 build left every
	-- recorded delivery and unit line identical and moved nothing but the engine's
	-- SYNCRESPONSE checksum (NETPERLEG 33), because the game ends 210 frames later
	-- and nothing consumed the stale cargo entry. Destroying the transport at f=4620
	-- runs its release path over its cargo bookkeeping (CUnit::KillUnit ->
	-- transportedUnits), the idea's "destroy the loaded transport" step, so the
	-- consequence lands in the recorded deliveries and unit lines before END_FRAME.
	if f == 4620 then phase(f, 'late-transport-death', function()
		local p = spawned.latePair
		if p and Spring.ValidUnitID(p.t) then Spring.DestroyUnit(p.t, false, false) end
	end) end

	-- 24 Sep 2026: one whole-map height change, late and isolated (from the test session's review, comment 7 in
	-- new 66.txt). A rectangle equal to the whole map takes the engine's separate 'initialize' branch
	-- (ReadMap.cpp:522: a full recompute of the centre, mip, normal and slope maps, and the unsynced update pushed
	-- without the LOS check, :542), which the legs' crater-sized changes never reach. Every ground unit's height
	-- follows, so the 'u' lines, the synced grid, its unsynced copy (compared again from 4680 under the wrapper's
	-- quiet-window rule) and the cursor pick at 4561 (its ground points come from the unsynced heightmap, R1-015)
	-- all see it. Placed after the chat window's end marker (4500) and before the late transport pair (4560).
	if f == 4530 then phase(f, 'whole-map-heights', function()
		Spring.AdjustHeightMap(0, 0, Game.mapSizeX, Game.mapSizeZ, 1)
	end) end
	-- B9 / C2-UNWRAPPED: one synced metal-map write on the empty coastal strip, read by the 'mm' columns from 4560
	if f == 4535 then phase(f, 'metal-write', function() Spring.SetMetalAmount(25, 100, 7.5) end) end

	-- (1 Oct 2026: the gui leg's N03 scene of 25 Sep 2026 - 'n03-decoy' / 'n03-cloak' / 'n03-decloak' / 'n03-decoy-gone', three team-0
	-- commanders and an enemy solar on every host leg from 20 to 590 - is gone: its read left on 30 Sep 2026 for the player
	-- leg's 'pl-n03' below, whose own build proves it (runs-v3/20261001-003133-check); the scene had stayed on as dead content.)

	-- B13 / N02 (25 Sep 2026, the player leg): a team-0 factory (armlab) near the player's start, the player's own unit
	-- under the stock grid menu and quota widgets; WAIT at 30 holds its production so the queue the widget shows stays
	-- what the inputs made it. The inputs, holds and records are the widget's (chk3_oracle_ui.lua, the pl machine).
	if PL and f == 20 then phase(f, 'pl-factory', function()
		local fid = defID('armlab')
		local u = fid and Spring.CreateUnit(fid, 1700, ground(1700, 1400), 1400, 0, 0, false, false)
		if u then spawned.plfactory = u; Spring.SetGameRulesParam('chk_plfactory', u) end
	end) end
	if PL and f == 30 then phase(f, 'pl-wait', function()
		local u = spawned.plfactory
		if u and Spring.ValidUnitID(u) then Spring.GiveOrderToUnit(u, CMD.WAIT, {}, 0) end
	end) end
	-- B14 / N03 on the player leg (30 Sep 2026, fourth step): the scene the gui leg held from 25 Sep 2026 (removed
	-- 1 Oct 2026), created in the PL game - three team-0 commanders (plain / cloaked / decloaked), held under MoveCtrl, hold
	-- fire, and an enemy (team 1, the PL game's NullAI) solar collector 100 elmos from each - for the widget's read inside
	-- the plq0 hold at 310 (chk3_oracle_ui.lua n03step): the toggle on at 80 for two, off at 100 for one; gui3 quits at 360.
	-- 1 Oct 2026: the scene stands on the hill at the plateau's south-west end (x 60-160, z 2720-2920; land at 430-480
	-- in the map's heightmap), 931+ elmos from the B17 ghost site (500,1900). The gui leg's spot (500-600, 2050-2250)
	-- copied here on 30 Sep was 150-250 elmos from the site - inside the commanders' sight (450) - so the site never
	-- left team 0's LOS, no ghost was created, and the ghost captures read the commanders as grey blobs ('ghost
	-- plghost at X' in the baselines from c114acb0; 0 ghost retirements on gui3 in the counter run); a first move to
	-- 667+ elmos (runs-v3/20261001-152425-baseline) still gave no ghost: a dead ghost also needs no RADAR contact
	-- (UnitDrawerData.cpp UpdateUnitGhosts canSeeGhost) and the commander's radar reaches 700 (armcom.lua
	-- radardistance). The hill is also above the ghost captures' measure region (window y 100-449 under the camera of
	-- frame 20: z <= ~2380).
	if PL and f == 20 then phase(f, 'pl-n03', function()
		local did = defID('armcom')
		if not did then return end
		for _, p in ipairs({ { 'plain', 60, 2720 }, { 'cloaked', 160, 2820 }, { 'decloaked', 60, 2920 } }) do
			local u = Spring.CreateUnit(did, p[2], ground(p[2], p[3]), p[3], 0, 0, false, false)
			if u then
				Spring.MoveCtrl.Enable(u)
				-- (sixth step, 30 Sep 2026: no FIRE_STATE here - on the player's own units the stock Holdfire Fix widget answers
				-- it with net orders that landed at 34 or 35 and parted gui3's sync checksums; a WAIT as the factory's, and the
				-- weapons' range set to 0 so the solar 100 elmos away is never shot - no command, no callin)
				Spring.GiveOrderToUnit(u, CMD.WAIT, {}, 0)
				for w = 1, #(UnitDefs[did].weapons or {}) do Spring.SetUnitWeaponState(u, w, 'range', 0) end
				spawned['n03_' .. p[1]] = u
				Spring.SetGameRulesParam('chk_n03_' .. p[1], u)
			end
		end
		local sid = defID('armsolar')
		local e = sid and Spring.CreateUnit(sid, 60, ground(60, 2820), 2820, 0, 1, false, false)
		if e then
			Spring.MoveCtrl.Enable(e)
			spawned.n03t = e
			Spring.SetGameRulesParam('chk_n03target', e)
		end
	end) end
	if PL and f == 80 then phase(f, 'pl-n03-cloak', function()
		for _, tag in ipairs({ 'cloaked', 'decloaked' }) do
			local u = spawned['n03_' .. tag]
			-- (seventh step, 30 Sep 2026: the game's own cloak function instead of the WANT_CLOAK command - the command's callin made
			-- the stock widgets send FIRE_STATE orders to the player's units at a net-timed frame; GG.SetWantedCloaked is what
			-- unit_cloak.lua's own handler calls)
			if u and Spring.ValidUnitID(u) then
				if GG and GG.SetWantedCloaked then GG.SetWantedCloaked(u, 1) else Spring.SetUnitCloak(u, true) end
			end
		end
	end) end
	if PL and f == 100 then phase(f, 'pl-n03-decloak', function()
		local u = spawned.n03_decloaked
		if u and Spring.ValidUnitID(u) then
			if GG and GG.SetWantedCloaked then GG.SetWantedCloaked(u, 0) else Spring.SetUnitCloak(u, false) end
		end
	end) end
	-- B17 / N07 (25 Sep 2026, the player leg): the ghost of a transported building. The site at 500/1900 on the flat shelf
	-- west of the start (x 320-688, z 1850-1962 free land, the B16 tallies), 1000+ elmos from the player's commander and
	-- factory: an enemy nano turret (armnanotc: leavesghost, transportable) and an enemy transport (armatlas) at 500/1850,
	-- held under MoveCtrl; a team-0 flea (sight 600) at 500/1950 sees the site, so the turret carries LOS_PREVLOS for
	-- allyteam 0. 60: the flea 1200 elmos south - the site out of the player's LOS. 100: the transport takes the turret
	-- (LOAD_UNITS, then UnitAttach - the 'transport-load' pattern) - UnitLoaded -> unit_transported_building_ghost.lua ->
	-- SetUnitLeavesGhost(u, false, true) -> a GhostSolidObject at the old site (UnitDrawerData.cpp:593). 130: the transport
	-- carried 700 elmos east with the turret. 230: the flea back - the site seen again, the ghost removed (:231-247). The
	-- widget captures the site at 190 and 290 (chk3_oracle_ui.lua, the pl machine).
	if PL and f == 20 then phase(f, 'pl-ghost', function()
		local nid, aid, fid = defID('armnanotc'), defID('armatlas'), defID('armflea')
		local n = nid and Spring.CreateUnit(nid, 500, ground(500, 1900), 1900, 0, 1, false, false)
		local a = aid and Spring.CreateUnit(aid, 500, ground(500, 1850) + 80, 1850, 0, 1, false, false)
		local s = fid and Spring.CreateUnit(fid, 500, ground(500, 1950), 1950, 0, 0, false, false)
		if a then Spring.MoveCtrl.Enable(a); Spring.MoveCtrl.SetPosition(a, 500, ground(500, 1850) + 80, 1850) end
		if s then Spring.MoveCtrl.Enable(s) end
		-- (25 Sep 2026: a reference bot 150 elmos east stood here for one pin and went with the third form of the record -
		-- the ghost is measured as a grey blob at the site, no red measure is taken on these holds)
		spawned.plghost, spawned.platlas, spawned.plflea = n, a, s
		if n then Spring.SetGameRulesParam('chk_plghost', n) end
	end) end
	if PL and f == 60 then phase(f, 'pl-ghost-hide', function()
		local s = spawned.plflea
		if s and Spring.ValidUnitID(s) then Spring.MoveCtrl.SetPosition(s, 500, ground(500, 3150), 3150) end
	end) end
	if PL and f == 100 then phase(f, 'pl-ghost-load', function()
		local n, a = spawned.plghost, spawned.platlas
		if n and a and Spring.ValidUnitID(n) and Spring.ValidUnitID(a) then
			Spring.GiveOrderToUnit(a, CMD.LOAD_UNITS, { n }, 0)
			local pl = Spring.GetUnitPieceList(a)
			Spring.UnitAttach(a, n, (type(pl) == 'table' and #pl > 0) and 1 or 0, true)
		end
	end) end
	if PL and f == 130 then phase(f, 'pl-ghost-carry', function()
		local a = spawned.platlas
		if a and Spring.ValidUnitID(a) then Spring.MoveCtrl.SetPosition(a, 1200, ground(1200, 1850) + 80, 1850) end
	end) end
	if PL and f == 230 then phase(f, 'pl-ghost-reveal', function()
		local s = spawned.plflea
		-- 25 Sep 2026: back 250 elmos south of the site (sight 600 reaches it and the reference), outside the site's box
		if s and Spring.ValidUnitID(s) then Spring.MoveCtrl.SetPosition(s, 500, ground(500, 2150), 2150) end
	end) end

	-- B18 / N08 (25 Sep 2026, gui2): "Game-end statistics texture/UI GL context ... Real GameOver -> stock awards -> native
	-- graphs/team stats; observe actual graph texture". The game over declared at 400 through the public synced API
	-- (Spring.GameOver({1}) -> CGame::GameEnd, Game.cpp:1830-1861: the GameOver callins - BAR's awards - and
	-- CEndGameBox::Create, the constructor whose graph texture the row is about; game_end.lua ends its games through
	-- this same call), allyteam 1 the winner (team 0's allyteam is dead on gui2). No team dies for it: the first two
	-- forms killed team 2 at 380 - the base engine access-violated with its NullAI alive (fault-triggers.md exclusion
	-- #17, pin b18), then with the AI removed at 200 BAR's game_end held the game over back by maxDeathFrame + 70
	-- frames (game_end.lua:425-426; game_team_death_effect.lua:52-63 draws the synced random stream for the stagger)
	-- so nothing was up at 470 and the frame itself was keyed to the 9q hold's landing (pin b18b), and team 2's sixteen
	-- units are the minimap dot record. The unsynced half sets speed 1 at 420, shows the box at 440 and holds the frame
	-- at 720 for the external capture 'endgraph' (see there and chk3_oracle_ui.lua / chk3-run.ps1).
	-- B11 / C2-VIEW (25 Sep 2026, gui2): the scenes. (1) root vs piece: a bot with an EMPTY Lua unit script whose root
	-- position alternates between x0 and x0 + d every frame under MoveCtrl while its root piece is moved by the opposite
	-- offset (Spring.UnitScript.Move without a speed: at once) - a subject the game draws stationary at x0 for every
	-- interpolation, the root and the pieces being interpolated over the same endpoints by the same offset
	-- (ModelVertProgGL4.glsl:312-314, 342-344, timeInfo.w; ModelDrawerData.h:172-195 writes both pairs); a root
	-- endpoint one frame old draws it 0.5 d off. (2) the stock Ground AO plate and (3) the stock selection circle
	-- (Selected Units GL4) are BAR's DrawPrimitiveAtUnit instances: their shader lerps the unit's previous and current
	-- synced transforms from the engine's transforms buffer by the draw offset (DrawPrimitiveAtUnit.vert.glsl:81,
	-- LuaShader.lua GetModelWorldTransform; the buffer's pairs written by ModelDrawerData.h:172-195), the base index
	-- handed to the instance by the Lua query (LuaVBOImpl.cpp InstanceDataFromGetData) - the same pair the model's own
	-- draw reads (3DModelVAO.cpp:293): an armmex alternating between z0 and z0 + 2d draws model and plate at z0 + d with
	-- the offset held at 0.5; an instance handed another pair draws its plate elsewhere (30 Sep 2026: the plate hold's
	-- ground is a flat colour under a straight-down camera, so the plate's darkening is a class of its own - the widget's
	-- chkora_camc2 / chkora_c2tex). (4) a shield generator: the explicit-index read Spring.GetUnitShieldState(u, 1) against the omitted
	-- read after the power was set INSIDE the stepped frame of the hold ('chkora:c2:shield', the 9q pattern;
	-- LuaSyncedRead.cpp:5012-5018 read the live weapon on both paths; the synced half reads the explicit form once
	-- before it sets the power, as a game would). (5) terrain: a wall raised by AdjustHeightMap between the camera and
	-- a bot (A) hides it while a second bot (C) beside the wall stays visible; a terrain rectangle the renderer never
	-- processes (ReadMap.cpp:502-514) leaves the wall undrawn. (6) grass: withdrawn (30 Sep 2026, operator's review:
	-- the stock grass takes its heights at load, so no height-texture fault can show). (7) icons: a bot
	-- in the radar of allyteam 3 (a radar tower 1500 north, radar 2100, sight 680) and in the sight of allyteam 4 (a
	-- flea 1500 east given a 2000 sight radius); the spectator's view switched to team 3 with full view off gives the
	-- default (radar) icon, the switch refreshed by CUnitDrawerData::PlayerChanged (UnitDrawerData.cpp:725-729) - the
	-- refresh skipped keeps the typed icon.
	if GUI2 and f == 362 then phase(f, 'gui2-c2view', function()
		local H = ground(352, 8650)
		Spring.LevelHeightMap(800, 8300, 3400, 9100, H)
		-- (fourth form: the map's features on the strip go - their shadows are dark blobs the plate measure would count)
		for _, fid in ipairs(Spring.GetFeaturesInRectangle(800, 8300, 3400, 9100) or {}) do Spring.DestroyFeature(fid) end
		-- (sixth form: an armmex for the plate - 33 high with a 5 x 5 plate, on the strip's sand; the armllt's tall black
		-- body and red top read as blobs at the endpoint anchor above the midpoint)
		local bid, lid, gid, rid, fid = defID(ROLES.bots[1]), defID('armmex'), defID(ROLES.shield[1]), defID(ROLES.radar[1]), defID('armflea')
		local function mk(def, team, x, z)
			local u = def and Spring.CreateUnit(def, x, ground(x, z), z, 0, team, false, false)
			if u then Spring.MoveCtrl.Enable(u); Spring.GiveOrderToUnit(u, CMD.FIRE_STATE, { 0 }, 0) end
			return u
		end
		local U = C2.u
		U.root = mk(bid, 1, C2.root, C2.z)
		if U.root then Spring.UnitScript.CreateScript(U.root, {}) end
		U.plate = mk(lid, 1, C2.plate, C2.z)
		-- (third form of the plate measure, 30 Sep 2026: an armllt 200 east of the mex is the plate hold's subject - its 87 %
		-- plate core shows round its small footprint from above, the mex's lies under its model; the mex keeps c2back / c2freeze)
		U.plate2 = mk(defID('armllt'), 1, C2.plate + 200, C2.z)
		-- (eighth form: an unarmed constructor for the selection scene - a selected ARMED bot gets the stock attack-range
		-- ring, a thin red circle clipped by the measured square and present or not by wall time; MEASURED, pin b11)
		U.sel = mk(defID(ROLES.builders[1]), 1, C2.sel, C2.z)
		U.shield = mk(gid, 1, C2.shield, C2.z)
		if U.shield then Spring.SetUnitShieldState(U.shield, 1, false, 6175) end
		U.terrA = mk(bid, 1, C2.terrain, C2.z)
		U.terrC = mk(bid, 1, C2.terrain + 150, C2.z)
		-- 26 Sep 2026 (F5): the icon unit is a commander - its typed icon (armcom, size 1.84) differs from the default radar ring
		-- (size 1.0); the bot's 0.735 read as the same ~12 px ring, so a kept icon and a refreshed one could not be told apart
		-- (the refresh build passed, 26 Sep 2026 01:30)
		U.iconX = mk(defID('armcom') or bid, 1, C2.icons, C2.z)
		U.iconR = mk(rid, 3, C2.icons, C2.z - 1500)
		U.iconL = mk(fid, 4, C2.icons + 1500, C2.z)
		if U.iconL then Spring.SetUnitSensorRadius(U.iconL, 'los', 2000) end
		-- 26 Sep 2026 (F6 / N01b): a Gaia bot for the stock self-destruct icon holds, at the self-D spot
		U.selfd = mk(bid, Spring.GetGaiaTeamID(), C2.selfd, C2.selfdz)
		-- 26 Sep 2026 (F4): the features of the self-D spot go (trunks and shadows are blobs). (30 Sep 2026: the grass pit's
		-- rectangle left with the withdrawn grass scene. This one's x bounds run high to low - 4252 to 3502 - so
		-- GetFeaturesInRectangle, LuaSyncedRead.cpp:3471-3475, returns nothing for it and no feature has ever gone here.)
		-- (30 Sep 2026: 3502 was C2.crater + 300; the crater scene is gone and the rectangle keeps its numbers)
		for _, r in ipairs({ { C2.selfd - 300, C2.selfdz - 300, 3502, C2.selfdz + 300 } }) do
			for _, fid in ipairs(Spring.GetFeaturesInRectangle(r[1], r[2], r[3], r[4]) or {}) do Spring.DestroyFeature(fid) end
		end
		Spring.SetGameRulesParam('chk_c2sel', U.sel or 0)
		SendToUnsynced('chkc2', 'units', U.root or 0, U.plate or 0, U.sel or 0, U.shield or 0, U.terrA or 0, U.terrC or 0, U.iconX or 0, C2.gx or -1, C2.gz or -1)
	end) end
	if GUI2 and f >= 364 and f <= 810 and C2.u.root then
		-- the root scene along x by d; the plate and selection scenes along z by 2 d (fourth form: the building's shadow
		-- lies along x, so the endpoints stand clear of it above and below the midpoint on screen)
		local dx = ((f % 2) == 0) and C2.d or 0
		local dz = ((f % 2) == 0) and C2.d or 0   -- (fifth form: 200 - 400 of depth projected 241 px at this pitch)
		if C2.u.root and Spring.ValidUnitID(C2.u.root) then
			Spring.MoveCtrl.SetPosition(C2.u.root, C2.root + dx, ground(C2.root + dx, C2.z), C2.z)
			Spring.UnitScript.CallAsUnit(C2.u.root, function() Spring.UnitScript.Move(1, 1, -dx) end)
		end
		for _, e in ipairs({ { C2.u.plate, C2.plate }, { C2.u.plate2, C2.plate + 200 }, { C2.u.sel, C2.sel } }) do
			local u, x0 = e[1], e[2]
			if u and Spring.ValidUnitID(u) then Spring.MoveCtrl.SetPosition(u, x0, ground(x0, C2.z + dz), C2.z + dz) end
		end
	end
	-- rt freeze (review row 77, 30 Sep 2026): the plate scene's unit keeps alternating along z to the quit (811-1040) for
	-- the 1020 hold's second capture 'c2freeze' (the unsynced hold machine); nothing is recorded on gui2 after 360
	if GUI2 and f > 810 and f <= 1040 and C2.u.plate and Spring.ValidUnitID(C2.u.plate) then
		local dz = ((f % 2) == 0) and C2.d or 0
		Spring.MoveCtrl.SetPosition(C2.u.plate, C2.plate, ground(C2.plate, C2.z + dz), C2.z + dz)
	end
	if GUI2 and C2.shieldArmed then
		-- the stepped frame of the shield hold: an explicit read (as a game does before it acts), then the power set
		C2.shieldArmed = false
		local u = C2.u.shield
		if u and Spring.ValidUnitID(u) then
			local _ = Spring.GetUnitShieldState(u, 1)
			Spring.SetUnitShieldState(u, 1, false, 0)
		end
		SendToUnsynced('chkc2', 'shieldset', f)
	end
	-- review row 55 (1 Oct 2026): three projectiles held still in the air for the c2icons hold's visible-projectiles read
	-- (the unsynced half's 'vproj' line): a cannon shell with speed 0 and gravity 0 stays where it is spawned until its ttl;
	-- 600 south of the icons spot (behind the c2selfd FPS cameras at that x) and 2550 from team 3's radar tower (sight 680).
	if GUI2 and f == 630 then phase(f, 'gui2-c2vproj', function()
		local vid = defID(ROLES.vehicles[1])
		local wd = vid and UnitDefs[vid].weapons and UnitDefs[vid].weapons[1] and UnitDefs[vid].weapons[1].weaponDef
		if not wd then return end
		local ids = {}
		for k = 0, 2 do
			local x, z = C2.icons + 300 + 100 * k, C2.z + 1050
			ids[#ids + 1] = Spring.SpawnProjectile(wd, { pos = { x, ground(x, z) + 300, z }, speed = { 0, 0, 0 }, gravity = 0, ttl = 3000, team = 1 }) or -1
		end
		SendToUnsynced('chkc2', 'vproj', ids[1], ids[2], ids[3])
	end) end
	if GUI2 and f == 590 then phase(f, 'gui2-c2wall', function() Spring.AdjustHeightMap(C2.terrain - 80, C2.z + 100, C2.terrain + 48, C2.z + 140, 250) end) end
	-- (25 Sep 2026: the game over moved from 400 to 760 to make room for the C2-VIEW holds; everything of the end-game
	-- block moved with it, +360)
	-- 26 Sep 2026 (F6 / N01b): SELFD to the self-D bot at 750 (the countdown runs; the 'c2selfd' hold at 770 shows the stock
	-- skull with its number), SELFD again at 775 (the toggle cancels it: 'c2selfd2' at 820 shows nothing - comment 5: 'Ordering
	-- Self-D shows no countdown; cancelling leaves a skull with no number' is the inverted picture a port gives)
	-- (26 Sep 2026, third form: SELFD at 700 for the 720 hold's second capture 'c2selfd', cancelled at 725 for the 770 hold
	-- 'c2selfd2' - two holds, not three: LuaUI's memory cliff sits at an absolute frame (~1055) and the end-game hold must
	-- stay before it)
	if GUI2 and f == 700 then phase(f, 'gui2-c2selfd', function() if C2.u.selfd and Spring.ValidUnitID(C2.u.selfd) then Spring.GiveOrderToUnit(C2.u.selfd, CMD.SELFD, {}, 0) end end) end
	if GUI2 and f == 725 then phase(f, 'gui2-c2selfd-cancel', function() if C2.u.selfd and Spring.ValidUnitID(C2.u.selfd) then Spring.GiveOrderToUnit(C2.u.selfd, CMD.SELFD, {}, 0) end end) end
	-- (26 Sep 2026: the game over at 810, +50 for the two holds above; the end-game block moved with it and shortened -
	-- LuaUI runs out of its memory at ~1055 whatever the game over's frame: measured 1054-1076 with it at 760 and 1055
	-- with it at 860)
	if GUI2 and f == 810 then phase(f, 'gui2-endgame', function() Spring.GameOver({ 1 }) end) end
	-- B16 / N06 (24 Sep 2026): a Gaia builder on the empty coastal strip, held in place, its queue appended to with
	-- the SHIFT option twice every frame from 2001 to 4000 (the two oldest orders removed, so it stays ~20 long); the
	-- gui leg's widget selects it and keeps its build placement active with the queue key on meanwhile (see
	-- chk3_oracle_ui.lua). Nothing recorded of the queue's rendering: the sync and exit-code arms; the 'cmd' columns
	-- list its queue at the checkpoints.
	-- 25 Sep 2026 (measured against pins b20l and b16m, five diagnostic runs): THREE things had kept the queue empty in
	-- every pin so far. (1) The orders' squares must lie beyond the builder's reach (armck builddistance 130): inside
	-- it every order was executed and finished at once (EV 2040: UnitCmdDone + UnitIdle every frame); the builder
	-- cannot move under MoveCtrl, CBuilderCAI::MoveInBuildRange sets a goal and waits, so a far order stays queued.
	-- (2) The squares must be 32 elmos apart: CCommandAI::GetCancelQueued treats a queued build order within half a
	-- footprint of an existing one (2 x |dx| <= 32 for the 2x2 tooth) as the SAME order and CancelCommands removes it,
	-- pushing a STOP when it was the head - at 16 elmos every new order cancelled the previous one (measured: the
	-- queue read 0 right after each frame's pair, UnitCmdDone 0 lines). (3) The coastal strip is the nuke silo's
	-- range: spawned.silo[2] keeps the 'nuke-launch' attack-ground order at (384, 1152) (meta) and fires every
	-- stockpile, the anti-nuke stands at (384, 1920), and the builder at (400, 2200) died to the second nuke at about
	-- 2200 (EV 2220 UnitDestroyed by the silo, neutral or not). The scene therefore stands on a free flat area far from
	-- both points (the builder at BX, BZ below; the grid 300 elmos east of it, 24 x 8 squares at 32, every square free
	-- by TestBuildOrder in the diagnostic run), the builder neutral as well (Weapon.cpp:755: no automatic targeting).
	if f == 2000 then phase(f, 'shift-builder', function()
		local bid, wid = defID(ROLES.builders[1]), defID('armdrag')
		if not (bid and wid) then return end
		local b = Spring.CreateUnit(bid, 9760, ground(9760, 5612), 5612, 0, Spring.GetGaiaTeamID(), false, false)
		if b then
			Spring.MoveCtrl.Enable(b)
			Spring.SetUnitNeutral(b, true)   -- 25 Sep 2026: out of every unit's automatic targeting (see the note above)
			spawned.shiftBuilder, spawned.shiftWall = b, wid
			Spring.SetGameRulesParam('chk_shiftbuilder', b)
		end
	end) end
	if f >= 2001 and f <= 4000 and spawned.shiftBuilder and Spring.ValidUnitID(spawned.shiftBuilder) then
		local b, wid = spawned.shiftBuilder, spawned.shiftWall
		local i = f - 2001
		for k = 0, 1 do
			local x, z = 10000 + ((2 * i + k) % 24) * 32, 5500 + (math.floor((2 * i + k) / 24) % 8) * 32
			Spring.GiveOrderToUnit(b, -wid, { x, ground(x, z), z, 0 }, CMD.OPT_SHIFT)
		end
		if (Spring.GetUnitCommandCount(b) or 0) > 22 then
			local q = Spring.GetUnitCommands(b, 2) or {}
			if q[1] and q[2] then Spring.GiveOrderToUnit(b, CMD.REMOVE, { q[1].tag, q[2].tag }, 0) end
		end
	end
	if f == 4010 then phase(f, 'shift-builder-gone', function()
		local b = spawned.shiftBuilder
		if b and Spring.ValidUnitID(b) then Spring.DestroyUnit(b, false, true) end
		Spring.SetGameRulesParam('chk_shiftbuilder', nil)
	end) end
	if f == 4620 then phase(f, 'late-jammer-off', function()
		local j = spawned.lateJammer
		if j and Spring.ValidUnitID(j) then Spring.GiveOrderToUnit(j, CMD.ONOFF, { 0 }, 0) end
	end) end
	if f == 4680 then phase(f, 'late-jammer-on', function()
		local j = spawned.lateJammer
		if j and Spring.ValidUnitID(j) then Spring.GiveOrderToUnit(j, CMD.ONOFF, { 1 }, 0) end
	end) end

	-- gui2 (25 Sep 2026, B18): its checkpoint records stop at 360 - the synced random stream's position past the 9q hold is
	-- keyed to the hold's net-timed landing (the wind, wind-driven pieces and a feature at S 480 differed between pin
	-- b18b's baseline and its check); the capture stream is the only record after
	-- gui3 (5 Oct 2026, the operator: each leg ends on its own event): its checkpoint records stop below its last hold
	-- (plq0, requested at 310; the widget's PL_HOLDS) - the 360 checkpoint followed that pause's net-timed landing, as
	-- gui2's past 360 follow the 9q hold's; nothing of the leg is recorded past frame 310 (the widget's REC_LAST)
	if f % CHECK_EVERY == 0 and f <= (GUI2 and 360 or PL and 300 or END_FRAME) then ship(f) end
	if f % DEEP_EVERY == 0 and f <= (GUI2 and 360 or PL and 300 or END_FRAME) then shipDeep(f) end
	if f == END_FRAME then SendToUnsynced('chkEnd', f) end
end

-- XP-1: see 'stockpile-churn' above. A completion callin of the anti (f=310) or of the late Gaia anti-nuke
-- ('xp-callin-reads', 24 cycles) arms the write; that frame's GameFramePost
-- performs it, after the LuaUI push of the same event and before the frame ends.
local antiBumpFrame, antiBumpUnits = nil, {}
function gadget:StockpileChanged(u, d, t, w, o, n)
	local early = spawned.anti and u == spawned.anti[1]
	local late = spawned.xp and spawned.xp.Cset and spawned.xp.Cset[u]
	if (early or late) and o == 0 and n == 1 then
		-- B24: every unit whose build completed in this frame is overwritten in GameFramePost (16 per frame late)
		local f = Spring.GetGameFrame()
		if antiBumpFrame ~= f then antiBumpFrame, antiBumpUnits = f, {} end
		antiBumpUnits[#antiBumpUnits + 1] = u
	end
end
function gadget:GameFramePost(f)
	if antiBumpFrame == f then
		local us = antiBumpUnits
		antiBumpFrame, antiBumpUnits = nil, {}
		for _, u in ipairs(us) do
			if Spring.ValidUnitID(u) then Spring.SetUnitStockpile(u, 3) end
		end
	end
end

-- D4 / E2: mutate ANOTHER unit's MoveCtrl from inside a damage callin
function gadget:UnitDamaged(uID)
	if mcArmed then
		mcArmed = false
		local all = Spring.GetTeamUnits(SIDES[1].team) or {}
		local victim = all[1]
		if victim and victim ~= uID then
			pcall(function()
				Spring.MoveCtrl.Enable(victim)
				Spring.MoveCtrl.SetPosition(victim, 3100, ground(3100, 1450), 1450)
				Spring.MoveCtrl.Disable(victim)
			end)
		end
	end
end

-- K2: arrival frames carry net timing variance, so this MUST stay a no-op.
-- 9q (16 Sep 2026): the two named messages are the exception. They are sent only while the game is
-- PAUSED (the unsynced state machine), so the frame boundary they land on is the paused one on every
-- leg (NETMSG_LUAMSG is dispatched as it arrives, NetCommands.cpp:1027). Nothing is recorded here:
-- the synced state moves and the unsynced half is told.
function gadget:RecvLuaMsg(msg, playerID)
	if msg == 'chkora:9q:move' then
		if Q9.test then Spring.MoveCtrl.SetPosition(Q9.test, Q9.bx, ground(Q9.bx, Q9.bz), Q9.bz) end
		SendToUnsynced('chk9q', 'moved')
	elseif msg == 'chkora:9q:arm' then
		Q9.armed = true
		SendToUnsynced('chk9q', 'armed')
	elseif msg == 'chkora:9q:armcreate' then
		-- B22: the creation rides a SECOND single step, taken after the 9q capture was acknowledged (gui2)
		Q9.armedCreate = true
		SendToUnsynced('chk9q', 'armedcreate')
	elseif msg == 'chkora:9q:armkill' then
		-- B15 / N04: the kill rides a THIRD single step, taken after the 9r capture was acknowledged (gui2)
		Q9.armedKill = true
		SendToUnsynced('chk9q', 'armedkill')
	elseif msg == 'chkora:c2:shield' then
		-- B11 / C2-VIEW: the shield power change rides the single step of the 'c2shield' hold (gui2)
		C2.shieldArmed = true
		SendToUnsynced('chkc2', 'shieldarmed')
	elseif msg == 'chkora:endread' then
		-- C1 (30 Sep 2026): the paused END read - the synced grids and ground reads of this (paused) frame, for the
		-- unsynced half's raw record (a net message is processed while the game is paused; no synced state changes)
		SendToUnsynced('chkEndRead', Spring.GetGameFrame() or -1, gridHM(), gridHMT(), dguLine())
	elseif msg == 'chkora:c2:freeze' then
		-- rt freeze (30 Sep 2026): a network message processed while the 1020 hold is held; nothing synced changes, the
		-- unsynced half is told it arrived before it marks the capture
		SendToUnsynced('chkc2', 'freezeack')
	end
end

--------------------------------------------------------------------------------
else -- UNSYNCED half: sim-neutral only
--------------------------------------------------------------------------------

local RESULTS = 'chk_results.txt'
-- R1-009 / N2-029 (7 Sep 2026): the client pair's per-leg lifecycle, from the leg's config
-- (Spring.GetConfigInt is unsynced-only, hence here). ChkQuitFrame > 0 quits the process at that
-- frame (c1: 330, a real connection loss for its host), never while a hold is pending (holdPending, see GameFrame).
-- ChkPairHost = 1 marks the pair's host (hc; until 5 Oct 2026 a ChkQuitFrame of 26400 past END, which a slow host ran
-- into before its clients had left - its END read missing, leaderboard runs 20261005-035224 / -040129): from END it runs
-- on, serving, until the wrapper's marker 'chk3-quit.txt' appears in its write dir (its clients have exited), then
-- pauses, takes the END read and quits (startEndRead's 'awaiting' state), so its server outlives the rejoined client's
-- catch-up by construction and no frame count ends it. It does not pause at END: a client that needs frames past END
-- would then wait for frames the paused server never sends while the host waits for its exit (the sweep of 5 Oct 2026:
-- N2-029-rejoin-gets-no-packet-cache, a client rejoined without the packet cache at server frame ~690, reached only its
-- own frame ~4140 by the host's END pause; both legs ran into the wrapper's 10-minute box and the client's records, the
-- case's evidence, were lost). ChkClientLeg = 1 marks a client leg: it never starts the R1-023
-- second game, and it sends NOTHING to its host - every console command and Lua message the
-- unsynced half addresses to the server goes through sendToHost, so the host's game is the
-- stock scripted game and the client only observes it (a second sender would re-assert the
-- alliance, re-kill and re-load the AIs and re-pause at net-timed frames).
local QUIT_FRAME = Spring.GetConfigInt('ChkQuitFrame', 0) or 0
local PAIR_HOST = (Spring.GetConfigInt('ChkPairHost', 0) or 0) == 1
local CLIENT_LEG = (Spring.GetConfigInt('ChkClientLeg', 0) or 0) == 1
local function sendToHost(cmd) if not CLIENT_LEG then Spring.SendCommands(cmd) end end
-- Hold release (operator, 17 Sep 2026): a paused hold ends when the wrapper says its capture and its reads are done,
-- through a file it writes into this leg's write dir (chk3-run.ps1 Scan-Captures), never on a timer. The timer that
-- remains is a loud fail-safe: a hold it releases echoes a 'chkora:' line the UI oracle records per leg, so the leg
-- fails against its baseline instead of carrying a capture of the wrong frame.
local HOLD_FAILSAFE = 60
local function ackSeen(name)
	local fh = io.open('chk_ack_' .. name .. '.txt', 'r')
	if fh then fh:close(); return true end
	return false
end
local buf, bn = {}, 0
local sbuf, sn = {}, 0
local wrote = false
-- C1 (30 Sep 2026, review row 99; the operator's ruling of the same day): the paused END read. The unsynced corner
-- heightmap is refilled only in CReadMap::UpdateDraw (ReadMap.cpp:492-514), once per main-loop iteration, at most 128
-- rectangles a call, from a queue that fight craters feed without bound, after ClientReadNet ran the frames queued
-- since the previous iteration (up to 15 x speed of them on a host, NetCommands.cpp:241 / :615). So no checkpoint
-- margin makes a read sit after the refresh by construction. This does: at END the host legs (h1/h4/h32/gui/sv; hc at
-- its quit marker, once its clients left - see PAIR_HOST) PAUSE the game, wait for one full main-loop iteration in which no
-- UnsyncedHeightMapUpdate callin fired (UpdateDraw fires it for every refreshed rectangle, ReadMap.cpp:502-510: none
-- across an iteration means its queue was empty, and paused, no frame adds to it), then ask the synced half for the
-- synced grids of the paused frame ('chkora:endread' -> 'chkEndRead') and write both sides RAW to chk_uhmend.txt:
-- the wrapper keeps that file beside the run (never digested: the paused frame and, with it, any crater between END
-- and the landing are net-timed) and reduces it to the unequal points ('<tag>-uhmend.txt', '#B UHMPERLEG <game>':
-- the base's game 1 reads none - the drained unsynced grid IS the synced grid - and its game 2 'uhm unequal 36,52' on
-- every reloading leg: two grid points cratered outside the local team's LOS and never seen again before END, which
-- HeightMapUpdateLOSCheck never pushes, ReadMap.cpp:797-833 - synced state). A refresh lost or stalled (K13, UHM, B26) stays unequal
-- there. Clients (c1, c2) write none: a network client's catch-up has no batch bound and a spectator cannot pause
-- (GameServer.cpp:1079-1080). The quit or reload follows the read (endRead.tail); the fail-safe below only ends a
-- stall, loudly (a TIMEOUT line in the raw file digests as its own FAIL).
local endRead = nil
local END_READ_FAILSAFE = 20
-- 5 Oct 2026 (the operator: each leg ends on its own event): the pair host's wait from END for its marker, running and
-- serving its clients, the 60% leg's external-wait pattern (paceUpdate: the marker polled every 0.5 s; the fail-safe,
-- 10 minutes - the wrapper's own leg box - ends a stall loudly: a TIMEOUT line in the raw file digests as its own FAIL).
-- The rejoined client exits about half a minute after the host's END on an idle machine; at the marker the host pauses
-- and the read's own 20 s fail-safe counts from there.
local END_WAIT_FAILSAFE = 600
local function endWrite(lines)
	local ok = pcall(function()
		local fh = io.open('chk_uhmend.txt', 'a')
		fh:write(concat(lines, '\n')); fh:write('\n'); fh:close()
	end)
	if not ok then Spring.Echo('[Chk3] WRITE FAILED (uhmend)') end
end
local function startEndRead(f, tail, await)
	if endRead then return end
	endRead = { state = await and 'awaiting' or 'pausing', t0 = Spring.GetTimer(), game = SECOND_GAME and 2 or 1, f = f, tail = tail, uhmSeen = false }
	if not await then sendToHost('pause') end
end
local function finishEndRead()
	local e = endRead
	e.state = 'done'
	e.tail()
end
local function endReadStep()
	local e = endRead
	if e.state == 'done' then return end
	local _, _, paused = Spring.GetGameSpeed()
	if e.state == 'pausing' then
		-- the pause landed before this Update (ClientReadNet ran first); UpdateDraw follows this Update
		if paused then e.state = 'draining'; e.uhmSeen = false end
	elseif e.state == 'awaiting' then
		-- the pair host, running on from END until its clients have exited (the wrapper's marker; END_WAIT_FAILSAFE above)
		local now = Spring.GetTimer()
		if not e.poll or Spring.DiffTimers(now, e.poll) > 0.5 then
			e.poll = now
			if VFS.FileExists('chk3-quit.txt', VFS.RAW) then e.state = 'pausing'; e.t0 = now; sendToHost('pause') end
		end
	elseif e.state == 'draining' then
		-- one full iteration since the flag was cleared: a callin in it means the queue was not empty yet
		if e.uhmSeen then e.uhmSeen = false
		else e.state = 'reading'; Spring.SendLuaRulesMsg('chkora:endread') end
	end
	if e.state ~= 'done' and Spring.DiffTimers(Spring.GetTimer(), e.t0) > (e.state == 'awaiting' and END_WAIT_FAILSAFE or END_READ_FAILSAFE) then
		Spring.Echo('chkora:endread-timeout ' .. e.state)
		endWrite({ fmt('endread TIMEOUT state=%s game=%d end=%d', e.state, e.game, e.f) })
		finishEndRead()
	end
end
local function onEndRead(_, f, hmS, hmtS, dguS)
	local e = endRead
	if not (e and e.state == 'reading') then return end
	endWrite({ fmt('endread game=%d end=%d frame=%s', e.game, e.f, tostring(f)),
	           'uhm synced ' .. tostring(hmS), 'uhm unsynced ' .. gridHM(),
	           'uhmt synced ' .. tostring(hmtS), 'uhmt unsynced ' .. gridHMT(),
	           'dgu synced ' .. tostring(dguS), 'dgu unsynced ' .. dguLine() })
	finishEndRead()
end
function gadget:UnsyncedHeightMapUpdate(x1, z1, x2, z2)
	if endRead then endRead.uhmSeen = true end
end

local function out(s) bn = bn + 1; buf[bn] = s end
local put_u = out
-- 8x / 9q (16 Sep 2026)
local HEADLESS_LEG = (Spring.GetConfigInt('ChkHeadlessLeg', 0) or 0) == 1
local chatv, chatn = {}, 0          -- 8x: every 'chkora:8x:' GotChatMsg delivery, in arrival order
local q9u = { state = nil, t0 = nil, frame = nil, draws = 0, test = nil, ref = nil, moved = false, armed = false }
-- items 3/4/5 (16 Sep 2026): the gui2 leg (wrapper cfg ChkGui2Leg = 1). Two paused holds with the world static.
local GUI2_LEG = (Spring.GetConfigInt('ChkGui2Leg', 0) or 0) == 1
-- the 60% leg (30 Sep 2026, review row 86; wrapper cfg ChkPaceLeg = 1; gui4's ChkRtLeg until then): see paceFrame below
local PACE_LEG = (Spring.GetConfigInt('ChkPaceLeg', 0) or 0) == 1
local PACE_START, PACE_FIRST = 240, 240   -- '/luarules bench_start' at 240 (the spawn at 300); timers from 240 on
local pace = { state = 'idle', t0 = nil, lines = {}, n = 0, cur = nil, msBase = nil, usBase = nil }
local paceWrite   -- the raw file write at the quit (assigned below GameFramePost; called from GameFrame's quit above it)
-- pl (25 Sep 2026): the player leg (wrapper cfg ChkPlLeg = 1), see the pl block of GameFrame
local PL_LEG = (Spring.GetConfigInt('ChkPlLeg', 0) or 0) == 1
local g2 = { hold = nil }
-- B11 / C2-VIEW (25 Sep 2026, gui2): the holds, their cameras and their markers (see the synced half's 'gui2-c2view')
-- (30 Sep 2026, review row 62: the two selection holds on multiples of three - 471, 522 - so the stock Attack Range GL4
-- widget, which adds and removes its ring in widget:Update only at a gameFrame that is a multiple of three
-- (gui_attackrange_gl4.lua:1103), gets that Update while paused: whether one ran between the selection at 445 and the
-- pause at 470 was net-timed - the ring stood in 4 of 7 healthy captures. The dip and the camera moves follow the frame.
-- 1 Oct 2026, third form: the widget's gameFrame at a paused hold is the client's last frame, one or two behind the
-- frame the pause was sent at, so the multiple of three held by chance; the game runs at speed 0.1 from 400 to the
-- c2select2 hold's release instead - every frame then carries ~20 Updates and the add after 445 and the remove after
-- 500 come within two frames by construction. 'ring c2select2 at A' once in seven healthy runs before it.
-- 2 Oct 2026, fourth form: the third form's window was cut by the c2plate hold's release at 420, whose 'after' set
-- speed 20 again (MEASURED, the engine logs: 'Speed set to 0.1' landing at 419 and 470, 'Speed set to 20.0' at 420),
-- so the selection at 445 ran at speed 20 and the ring's add fell to the hold's landing frame once more - 471, a
-- multiple of three, in 39 healthy October runs; 472 in runs-v3/20261002-024026-check ('ring c2select at none', no
-- green pixel in either attempt, every other gui2 block equal). The c2plate release keeps speed 0.1 now.)
local C2H = { [370] = 'c2root', [420] = 'c2plate', [471] = 'c2select', [522] = 'c2select2', [570] = 'c2shield',
              [620] = 'c2terrain', [670] = 'c2icons',
              [720] = 'c2selfd', [770] = 'c2selfd2' }   -- 26 Sep 2026: the self-D icon, its cancel
-- (25 Sep 2026, third form: the spots 400 elmos apart - 512 px under the camera, outside the measured 400x400)
local C2X = { c2root = 1352, c2plate = 2352, c2select = 1752, c2select2 = 1752, c2shield = 2552, c2terrain = 2952, c2icons = 4552,
              c2selfd = 4552, c2selfd2 = 4552, c2back = 2152, c2freeze = 2152 }
local C2U = { root = 0, plate = 0, sel = 0, shield = 0, terrA = 0, terrC = 0, iconX = 0, gx = -1, gz = -1, shieldArmed = false, shieldSet = nil }
local function c2Camera(name, settle)
	-- the widget's FPS camera over the content spot: 400 above and 400 south of it, pitched 45 degrees; the icon hold
	-- straight down from 6000, beyond the icon distance (UnitIconDist 200: 5477 elmos, UnitDrawerData.h:108)
	local px, cz, hgt = C2X[name], 8650, 400
	-- (26 Sep 2026: the aim 105 south of the content - the content then projects ~135 px above the centre, clear of the
	-- stock 'GAME PAUSED' text at the centre row that the dark and bright classes read at A on the first solo runs)
	if name == 'c2selfd' or name == 'c2selfd2' then cz = 9755 end   -- the self-D spot, 1000 south
	if name == 'c2icons' then hgt = 12000 end   -- (third form: 6000 left the bot a model of a few pixels)
	if name == 'c2plate' or name == 'c2select' or name == 'c2select2' or name == 'c2back' or name == 'c2freeze' then cz = 8750 end   -- the midpoint of their z alternation
	if px then pcall(function() Script.LuaUI.chkora_camc2(px, cz, hgt, name, settle) end) end   -- (the name: the plate hold's own view, 30 Sep 2026)
end
local function c2nz(v) if v == nil then return 'nil' end return tostring(v) end
local function c2Marker(name)
	local z, x0 = 8650, C2X[name]
	if name == 'c2selfd' or name == 'c2selfd2' then z = 9650 end
	if name == 'c2selfd' or name == 'c2selfd2' then
		-- A the bot, B 35 below ground level: the stock skull and its number draw ~30 px under the model at this pitch
		Script.LuaUI.chkora_cap(name, x0, z, x0, z, nil, nil, nil, nil, nil, { B = -35 })
	elseif name == 'c2root' then
		-- A the subject (x0), B x0 - 100 and C x0 + 100 (the fault's two spots, by the frame's parity)
		Script.LuaUI.chkora_cap(name, x0, z, x0 - 100, z, x0 + 100, z, x0 + 100, z)
	elseif name == 'c2plate' or name == 'c2select' or name == 'c2select2' or name == 'c2back' or name == 'c2freeze' then
		-- A the interpolated spot (z + 100), B z and C z + 200 (the endpoints, along z since the fourth form)
		Script.LuaUI.chkora_cap(name, x0, z + 100, x0, z, x0, z + 200, x0, z + 200)
	elseif name == 'c2shield' then
		local u = C2U.shield
		out('#B GUIPERLEG c2shield')
		if u and u > 0 and Spring.ValidUnitID(u) then
			local e1, p1 = Spring.GetUnitShieldState(u)
			local e2, p2 = Spring.GetUnitShieldState(u, 1)
			out(fmt('shield omitted=%s,%s explicit=%s,%s', c2nz(e1), g(p1), c2nz(e2), g(p2)))
		else
			out('shield unavailable')
		end
		Script.LuaUI.chkora_cap(name, x0, z, x0, z)
	elseif name == 'c2terrain' then
		-- A the bot behind the wall, C the bot beside it
		Script.LuaUI.chkora_cap(name, x0, z, x0, z, x0 + 150, z, x0 + 150, z)
	elseif name == 'c2icons' then
		Script.LuaUI.chkora_cap(name, x0, z, x0, z)
	end
end
-- 5 Oct 2026 (the operator): a hold enters 'holding' here. A c2 hold sets its camera again on the held frame and asks the
-- widget to settle it (chkora_camc2 'settle': the camJob rule); its marker waits for chkora_c2settled() to name it (the
-- 'holding' state below), so its anchors are projected through the camera the capture shows, whatever ran before it
-- (the sets at hf - 45 and hf - 15 stay: they put the view there for the frames before the hold). The other holds keep
-- their marker 0.4 s in.
local function holdingFrom(h)
	h.state = 'holding'; h.t1 = Spring.GetTimer()
	if h.c2 then c2Camera(h.name, true) end
end
local function c2CameraSettled(name)
	local ok, s = pcall(function() return Script.LuaUI.chkora_c2settled() end)
	return ok and s == name
end
local function c2Release(h)
	if not h.c2 then return end
	Spring.SetVideoCapturingTimeOffset(0)
	if h.name == 'c2icons' then sendToHost('specteam 0'); sendToHost('specfullview 3') end
	-- review row 61 (30 Sep 2026): the plate hold's flat ground goes back to the map's texture
	if h.name == 'c2plate' then pcall(function() Script.LuaUI.chkora_c2tex(false) end) end
end
local function onC2(_, what, a1, a2, a3, a4, a5, a6, a7, a8, a9)
	if what == 'units' then
		C2U.root, C2U.plate, C2U.sel, C2U.shield, C2U.terrA, C2U.terrC, C2U.iconX, C2U.gx, C2U.gz = a1, a2, a3, a4, a5, a6, a7, a8, a9
		-- 4 Oct 2026 (the operator's decision): the plate scene's unit stays off the minimap. It alternates along z every
		-- frame to the quit (811-1040, for the 1020 hold's c2freeze capture), so the same hold's endgraph capture - the only
		-- c2 capture with a minimap record - read its icon at the landing frame's parity: 'mm 1 66' -> 'mm 1 63' when the
		-- hold landed at 1023 (wall-time variance, runs-v3/20261004-093922-check). The world view (c2freeze, c2back) still
		-- shows it; Spring.SetUnitNoMinimap is unsynced (CUnit::noMinimap, CR_MEMBER_UN).
		if C2U.plate and C2U.plate > 0 then Spring.SetUnitNoMinimap(C2U.plate, true) end
	elseif what == 'shieldarmed' then C2U.shieldArmed = true
	elseif what == 'shieldset' then C2U.shieldSet = a1
	elseif what == 'freezeack' then C2U.freezeAck = true
	elseif what == 'vproj' then C2U.vproj = { a1, a2, a3 } end   -- review row 55: the three still projectiles' ids
end

local function flush()
	if bn == 0 then return end
	local ok = pcall(function()
		local fh = io.open(RESULTS, 'a')
		fh:write(concat(buf, '\n')); fh:write('\n'); fh:close()
	end)
	if not ok then Spring.Echo('[Chk3] WRITE FAILED') end
	buf, bn = {}, 0
end

-- ------------------------- U: unsynced projection ---------------------------
-- The SAME projection read through the unsynced getters.  Its equality with S is
-- itself a check (lua-api#4/#5, sim-misc#3).  This handle is fullRead=true
-- (LuaHandleSynced.cpp:2456-2460), so it enumerates the full object class.
local function projectUnsynced(f)
	out(fmt('#B U %d', f))
	local us = Spring.GetAllUnits()
	sort(us)
	for _, u in ipairs(us) do
		local x, y, z    = Spring.GetUnitPosition(u)
		local vx, vy, vz = Spring.GetUnitVelocity(u)
		local hp, _, para, _, bld = Spring.GetUnitHealth(u)
		out(fmt('u %d %d %d %d %s %s %s %s %s %s %s %s %s %d %d %d',
			u, Spring.GetUnitDefID(u) or -1, Spring.GetUnitTeam(u) or -1,
			Spring.GetUnitAllyTeam(u) or -1,
			g(x), g(y), g(z), g(vx), g(vy), g(vz),
			g(hp), g(para), g(bld),
			Spring.GetUnitHeading(u) or 0,
			Spring.GetUnitIsStunned(u) and 1 or 0,
			Spring.GetUnitIsCloaked(u) and 1 or 0))
	end
	local fs = Spring.GetAllFeatures()
	sort(fs)
	for _, fid in ipairs(fs) do
		local x, y, z = Spring.GetFeaturePosition(fid)
		-- 5th return is reclaimLeft (LuaSyncedRead.cpp GetFeatureResources): the
		-- reclaim progress A7 needs; metal alone says nothing about reclaim.
		local m, _, e, _, rl = Spring.GetFeatureResources(fid)
		out(fmt('f %d %d %s %s %s %s %s %d %s', fid, Spring.GetFeatureDefID(fid) or -1,
			g(x), g(y), g(z), g(m), g(e), Spring.GetFeatureHeading(fid) or 0, g(rl)))
	end
	-- W7: the whole spatial-query FAMILY, because they are distinct read paths over
	-- the same object classes (not a count chosen to satisfy one finding).
	local q1 = Spring.GetProjectilesInRectangle(0, 0, Game.mapSizeX, Game.mapSizeZ) or {}
	local q2 = Spring.GetUnitsInRectangle(0, 0, Game.mapSizeX, Game.mapSizeZ) or {}
	local q3 = Spring.GetUnitsInSphere(Game.mapSizeX/2, 0, Game.mapSizeZ/2, 4000) or {}
	local q4 = Spring.GetUnitsInCylinder(Game.mapSizeX/2, Game.mapSizeZ/2, 4000) or {}
	local q5 = Spring.GetFeaturesInRectangle(0, 0, Game.mapSizeX, Game.mapSizeZ) or {}
	sort(q1)
	for _, p in ipairs(q1) do
		local x, y, z    = Spring.GetProjectilePosition(p)
		local vx, vy, vz = Spring.GetProjectileVelocity(p)
		out(fmt('p %d %s %s %s %s %s %s %d %d %d %s', p,
			g(x), g(y), g(z), g(vx), g(vy), g(vz),
			Spring.GetProjectileOwnerID(p) or -1,
			Spring.GetProjectileTeamID(p) or -1,
			Spring.GetProjectileIsIntercepted(p) and 1 or 0,
			g(Spring.GetProjectileTimeToLive(p))))
	end
	out(fmt('q %d %d %d %d %d', #q1, #q2, #q3, #q4, #q5))
	for _, t in ipairs(Spring.GetTeamList() or {}) do
		local mc, _, _, mi, me = Spring.GetTeamResources(t, 'metal')
		local ec, _, _, ei, ee = Spring.GetTeamResources(t, 'energy')
		out(fmt('t %d %s %s %s %s %s %s %d %d', t,
			g(mc), g(mi), g(me), g(ec), g(ei), g(ee),
			Spring.GetTeamUnitCount(t) or -1, Spring.GetTeamMaxUnits(t) or -1))
	end
	local wx, _, wz, ws = Spring.GetWind()
	out(fmt('w %s %s %s %s', g(wx), g(wz), g(ws), g(Spring.GetTidal())))
	out('dg ' .. dgLine(f, false))   -- B7 / C2-DIRECT, the unsynced side's answers (see dgLine; its ground normal and
	                                 -- traces: 'dgu' of the paused END read since 30 Sep 2026)
	out('mm ' .. mmLine())    -- B9 / C2-UNWRAPPED, the unsynced side's answers (see mmLine)
end

-- per-leg stream: proves the leg matrix is LIVE.  If --config ever stops applying,
-- leg agreement silently collapses into N identical runs and this is what catches
-- it.  Compared against this leg's own expected values only, never across legs.
local function projectPerLeg(f)
	out(fmt('#B PERLEG %d', f))
	-- (the unsynced heightmap read 'uhm' / 'uhmt' that stood here at every checkpoint on the headless legs, 4-24 Sep 2026,
	-- is the paused END read since 30 Sep 2026: see endRead below - a checkpoint read cannot be placed after the refresh
	-- by construction, the refresh being a bounded batch per main-loop iteration behind an unbounded queue)
	out(fmt('cfg wtc=%d', Spring.GetConfigInt('WorkerThreadCount', -1) or -1))
	out(fmt('sel %d', Spring.GetSelectedUnitsCount() or -1))
	-- R1-001 (5 Sep 2026): the same selection as ids and per-def tallies, read at
	-- this same moment. The S block arrives inside the synced GameFrame, BEFORE the
	-- unsynced churn reselects at f % 10 == 0, so a unit the synced half kills this
	-- frame is still in the set here while its death sequence runs on a build that
	-- lost the removal at death; on the base engine BAR's unit_dead.lua:18 takes it
	-- out inside the kill (Spring.SetUnitNoSelect -> LuaUnsyncedCtrl.cpp:2313 ->
	-- CSelectedUnitsHandler::RemoveUnit; measured in probe run 20260905-015936-quick),
	-- and DependentDied (SelectedUnitsHandler.cpp:728) is the second line at deletion.
	-- GetSelectedUnitsSorted / Counts resolve every selected id with no null check
	-- (LuaUnsyncedRead.cpp:441/461); a freed id there is the crash the wrapper's
	-- exit arm carries. Same object class and cadence as the count above.
	local ids = Spring.GetSelectedUnits() or {}
	sort(ids)
	out(fmt('selids %s', concat(ids, ',')))
	local byDef = Spring.GetSelectedUnitsSorted() or {}
	local ks = {}
	for k in pairs(byDef) do if type(k) == 'number' then ks[#ks + 1] = k end end
	sort(ks)
	local parts = {}
	for _, k in ipairs(ks) do parts[#parts + 1] = fmt('%d:%d', k, #(byDef[k] or {})) end
	out(fmt('seldefs %s', concat(parts, ',')))
	local tally = Spring.GetSelectedUnitsCounts() or {}
	ks = {}
	for k in pairs(tally) do if type(k) == 'number' then ks[#ks + 1] = k end end
	sort(ks)
	parts = {}
	for _, k in ipairs(ks) do parts[#parts + 1] = fmt('%d:%d', k, tally[k]) end
	out(fmt('seltally %s', concat(parts, ',')))
	-- AI presence: see projectAI below. It is NOT here, and NOT per-leg. Per-leg
	-- would not have helped anyway - per-leg compares a leg against its own baseline
	-- from a DIFFERENT RUN, so run-to-run instability breaks it exactly as it breaks
	-- cross-leg. The note at the top of this file claiming AI presence "lives in the
	-- per-leg block" described a design that was never built (P3-10).
end

-- ------------------- AI presence, in its own cross-leg block -----------------
-- P3-10. This replaces a read in gadget:Shutdown that was CONSTANT ZERO: 13 teams x
-- 4 legs x every run, one distinct value. GetAIInfo returns nothing for a team with
-- no registered skirmish AI (LuaSyncedRead.cpp:3057-3061), and by teardown the AIs
-- are already gone - so that read could only ever be 0. It was a live call recording
-- a dead answer, cited by W9 as "Spring.GetAIInfo per team every checkpoint (a team
-- silently losing its controller is read directly)". None of that was true.
--
-- WHY f <= 540 AND NOWHERE LATER. `aikill 2` is sent at f=600 and `aireload 1` at
-- f=1170 (:1135-1136), and both are UNSYNCED NET ACTIONS that land on a net-timed
-- frame - measured, at f=1260 one run read 'ai 1 1' and the next 'ai 1 0'. Every
-- checkpoint from 600 on is therefore inside a transition whose completion frame is
-- not reproducible. Sampling only at or before 540 is deterministic BY
-- CONSTRUCTION rather than by hope, and it is variable: teams 1 and 2 carry NullAI
-- (chk3-startscript.txt:85-86) and read 1, the other eleven read 0.
--
-- WHAT THIS DOES AND DOES NOT COVER. It detects a candidate in which AI
-- registration differs - a team that should have a controller and does not, or the
-- reverse. It does NOT detect "a team silently loses its controller mid-match",
-- which is what W9's record claimed: that transition is net-timed and no
-- deterministic collector can carry it. W9's citation is corrected to say so rather
-- than to keep claiming a detector that does not exist.
-- CORRECTION (2 Sep 2026): "teams 1 and 2 ... read 1" above was never true past
-- f=360. Team 2 dies in combat between f=300 and f=360 (synced; its t-record
-- isDead flips at S 360), the engine then destroys its AI with a SYNCED trigger
-- (EOH::DestroySkirmishAI at f=356 in a measured run), but the handler
-- deregistration GetAIInfo reads arrives as a NET message on a latency-timed
-- frame (f=386 that run) - so 'ai 2' flipped 1->0 at S 360 in some runs and
-- S 420 in others, and two stock-engine gui check legs FAILed on exactly that
-- line. Fix: record ai only for LIVE teams, the same live-set pattern as the u
-- records. A dead team's controller state is transitional by design; the death
-- itself is recorded deterministically by the t record's isDead in this stream.
-- The f<=540 window and the W9-family mechanism (a live team that should have
-- a controller and does not) are unchanged.
local function projectAI(f)
	if f > 540 then return end
	out(fmt('#B AI %d', f))
	for _, t in ipairs(Spring.GetTeamList() or {}) do
		local _, _, isDead = Spring.GetTeamInfo(t, false)
		if not isDead then
			local ok = Spring.GetAIInfo and (select(2, Spring.GetAIInfo(t)) ~= nil)
			out(fmt('ai %d %d', t, ok and 1 or 0))
		end
	end
end

-- ------------------- UD: deep unsynced projection ---------------------------
-- The same deep classes through the UNSYNCED read paths. E-vs-U divergence on the
-- command queue is CmdQueueSnapshotStale's whole detector: E/S hold the real queue,
-- U and L hold the boundary snapshot.
local function projectUnsyncedDeep(f)
	out(fmt('#B UD %d', f))
	local us = Spring.GetAllUnits()
	sort(us)
	for _, u in ipairs(us) do
		local ud = UnitDefs[Spring.GetUnitDefID(u) or -1]
		local nw = (ud and ud.weapons and #ud.weapons) or 0
		for wi = 1, nw do
			local px, py, pz, dx, dy, dz = Spring.GetUnitWeaponVectors(u, wi)
			put_u(fmt('wpn %d %d %s %s %s %s %s %s', u, wi, g(px), g(py), g(pz), g(dx), g(dy), g(dz)))
		end
		local cmds = Spring.GetUnitCommands(u, 4)
		if type(cmds) == 'table' then
			for ci, c in ipairs(cmds) do
				local ps = {}
				for _, v in ipairs(c.params or {}) do ps[#ps + 1] = g(v) end
				-- P3-3: c.options is pushed by PackCommand and was discarded, so two
				-- commands differing ONLY in their option bits compared equal.
				put_u(fmt('cmd %d %d %s %s %s %s', u, ci, tostring(c.id), tostring(c.tag),
					tostring(type(c.options) == 'table' and c.options.coded or c.options),
					concat(ps, ',')))
			end
		end
		local pieces = Spring.GetUnitPieceList(u)
		if type(pieces) == 'table' then
			for pi = 1, math.min(#pieces, 6) do
				local x, y, z, dxx, dyy, dzz = Spring.GetUnitPiecePosDir(u, pi)
				put_u(fmt('pc %d %d %s %s %s %s %s %s', u, pi, g(x), g(y), g(z), g(dxx), g(dyy), g(dzz)))
			end
		end
	end
end

-- SYNCED-bridge readback. Records the published value and the frame it was read
-- on as TWO RAW FIELDS and never differences them (R1) - the wrapper computes the
-- lag. Includes the numeric key O044's defect is about.
local function projectSyncedBridge(f)
	out(fmt('#B SYNCB %d', f))
	local t = SYNCED and SYNCED.chkora
	if type(t) == 'table' then
		out(fmt('syncb read=%d pub_f=%s pub_1=%s pub_s=%s', f,
			tostring(t.f), tostring(t[1]), tostring(t.s)))
	else
		out(fmt('syncb read=%d pub_f=nil pub_1=nil pub_s=nil', f))
	end
end

-- B5 / K25 (declared here, used by the receivers below and by the lifecycle record further down): the frame of the
-- leg's quit or reload request, nil until it is made (0 for the pair host's marker quit)
local lifeReq, lifeUpd = nil, 0
-- 1 Oct 2026 (the wall-time variance run's third check, runs-v3/20261001-065817-check): a client suspended inside its
-- quit window catches up under ClientReadNet's wall-time budget (NetCommands.cpp:257-277) and the quitforce sent at
-- QUIT_FRAME is honoured only at the main loop's top - c1 ran 330 -> 360 and wrote a whole extra checkpoint. Past the
-- request frame no checkpoint block is written: those frames are the engine's buffered catch-up, net-timed by
-- construction (the B5 lifecycle record allows for the same burst). The hosts set lifeReq only after their paused END
-- read, so their END blocks are untouched; a healthy client ends at its request frame and loses nothing.
local function afterRequest(f) return lifeReq ~= nil and f > lifeReq end
local sSkip = false
local function onS0(_, f) sSkip = afterRequest(f); if sSkip then return end; sbuf, sn = {}, 0 end
local function onSx(_, chunk) if sSkip then return end; sn = sn + 1; sbuf[sn] = chunk end
local function onS1(_, f)
	if sSkip then sSkip = false; return end
	out(fmt('#B S %d', f))
	out((concat(sbuf, '')))
	sbuf, sn = {}, 0
	projectUnsynced(f)
	projectPerLeg(f)
	projectAI(f)
	flush()
end

local dbuf, dn = {}, 0
local dSkip = false
local function onD0(_, f) dSkip = afterRequest(f); if dSkip then return end; dbuf, dn = {}, 0 end
local function onDx(_, chunk) if dSkip then return end; dn = dn + 1; dbuf[dn] = chunk end
local function onD1(_, f)
	if dSkip then dSkip = false; return end
	out(fmt('#B SD %d', f))
	out((concat(dbuf, '')))
	dbuf, dn = {}, 0
	projectUnsyncedDeep(f)
	projectSyncedBridge(f)
	flush()
end
local INIT_FRAME = -1   -- R1-023 / R1-031: the frame this unsynced half started at (0 = a fresh game); set in Initialize
-- B5 / K25 (24 Sep 2026): the quit/reload request's effective boundary. The base honours the request at the main
-- loop's top (SpringApp.cpp:927-931) after the frames already buffered ran (the pre-Update net tail, allowed and
-- never counted: its length is wall-clock) and after one Draw with the Lua Update (Game.cpp:1409). A GameFrame
-- delivered after that Update is a sim step past the boundary. 30 Sep 2026 (review row 36: the count the run kept is
-- gone, R1): each event is its own raw line, kept in order and written in the SHUTDOWN block - 'lifecycle request-update'
-- when the first Update after the request runs, 'lifecycle step-after-request' for every GameFrame delivered after it
-- (none on the base); the wrapper's digest sees their number.
local lifeLines, lifeN = {}, 0   -- (lifeReq / lifeUpd: declared above the S receivers, 1 Oct 2026)
local function lifeRequest(f) if not lifeReq then lifeReq = f end end
-- Unit 8 idea 4 (the flush-to-zero form, 3 Oct 2026): the reverse-brake scene's velocities, one message a frame from the
-- synced half (723-736 of the second game), written as one block when the last arrives
local ftzBuf, ftzN = {}, 0
local function onFtz(_, f, text)
	ftzN = ftzN + 1; ftzBuf[ftzN] = text
	if f == 736 then
		out('#B FTZ 736')
		out(concat(ftzBuf, '\n', 1, ftzN))
		flush()
		ftzBuf, ftzN = {}, 0
	end
end
local function onEnd(_, f)
	if wrote then return end
	wrote = true
	out(fmt('#B END %d', f))
	out(fmt('end frame=%d', Spring.GetGameFrame()))
	flush()
	-- R1-023 (7 Sep 2026): a fresh first game (not the second game, not a replay, not the sv leg
	-- loaded from a save) ends with Spring.Reload of the second script the wrapper wrote into the
	-- write dir (VFS.RAW resolves it there, rts/System/FileSystem/FileHandler.cpp:150); the reload
	-- runs in SpringApp's main loop before the next frame (SpringApp.cpp:924-926) and the second
	-- game's oracles start fresh, appending to the same result files. Everything else quits.
	-- R1-009 (7 Sep 2026): the pair's host keeps serving past END until its clients have exited (since 5 Oct 2026 the
	-- 'awaiting' state of the END read, see PAIR_HOST: no quit frame), then it pauses, takes the END read and quits, never
	-- reloads; a client leg quits here like every other leg but never starts the second game.
	if PAIR_HOST then
		startEndRead(f, function() flush(); lifeRequest(f); Spring.SendCommands('quitforce') end, true)
		return
	end
	local function tail()
		if not SECOND_GAME and INIT_FRAME == 0 and not Spring.IsReplay() and not CLIENT_LEG then
			local second = VFS.LoadFile('chk3-startscript-second.txt', VFS.RAW)
			if second and #second > 0 then lifeRequest(f); Spring.Reload(second); return end
		end
		lifeRequest(f)
		Spring.SendCommands('quitforce')
	end
	-- C1 (30 Sep 2026): the host legs pause and take the END read first (endRead above); the clients and the capture
	-- legs (gui2 / gui3 / gui4 never reach END) quit as before
	if CLIENT_LEG or GUI2_LEG or PACE_LEG or PL_LEG then tail() else startEndRead(f, tail) end
end

local pauseAt = nil

-- 25 Sep 2026 (gui2): team 1's units on the transport strip, the population of the churn and of the queued-callin
-- rule (see the churn below for why the 9q/9r units at x <= 404 stay out)
local GUI2_STRIP_X = 1000
-- N05 (review row 24; 30 Sep 2026, the operator's answers 6 and 16; 1 Oct 2026, ruling 36): the churn's selections carry
-- the N05 faults (broken-builds\N05-*: a dead unit's id kept in its group; a retired unit answered to a Lua select or a
-- shift-add). n05seen: every id the churn selected on this leg; at the end of each tick the ones no longer valid go
-- through Spring.SelectUnit and the append form of Spring.SelectUnitArray (both no-ops on the base: an invalid id is
-- skipped, LuaUnsyncedCtrl.cpp ParseSelectUnit) and the slice's first unit is append-selected once more (already
-- selected: no change on the base). Host legs only, never gui2; unsynced.
local n05seen, n05dead = {}, {}
local n05lines, n05n = {}, 0   -- the ticks' record lines until the next checkpoint's '#B N05PERLEG' block (fourth step)
local function gui2StripUnits()
	local units = {}
	for _, u in ipairs(Spring.GetTeamUnits(1) or {}) do
		local x = Spring.GetUnitPosition(u)
		if x and x >= GUI2_STRIP_X then units[#units + 1] = u end
	end
	return units
end

-- 5 Oct 2026 (the operator: each leg ends on its own event, never on a frame count that can overtake it): a capture leg's
-- scripted quit waits while one of its holds is pending - requested and not yet released. gui2's 1020 hold quits the
-- leg at its release (holdAfter); gui3's plq0 hold (310) releases from the widget (its PL hold machine, read through the
-- XCall chkora_plPending; a widget that is not there has no hold pending). A requested pause lands up to about 60 frames
-- late (the widget's backstop note: the lead plus its catch-up), past the 1050 and 360 quits (gui2's was overtaken,
-- runs-v3/20260930-213642-check); a hold requested before the quit frame is pending at it, so the quit follows its release.
local quitSent = false
local function holdPending()
	if GUI2_LEG then return g2.hold ~= nil and g2.hold.state ~= 'done' end
	if PL_LEG then
		local ok, p = pcall(function() return Script.LuaUI.chkora_plPending() end)
		return ok and p == true
	end
	return false
end

function gadget:GameFrame(f)
	if lifeUpd == 1 then lifeN = lifeN + 1; lifeLines[lifeN] = 'lifecycle step-after-request' end   -- B5: a sim step after the request's first Update
	-- R1-009 (7 Sep 2026): the scripted quit of a client-pair leg (see QUIT_FRAME above); the capture legs' quits at the
	-- first frame from QUIT_FRAME on with no hold pending (holdPending above)
	if QUIT_FRAME > 0 and f >= QUIT_FRAME and not quitSent and not holdPending() then
		quitSent = true
		paceWrite(); flush(); lifeRequest(f); Spring.SendCommands('quitforce')
	end
	-- the 60% leg (30 Sep 2026; review row 86, untrusted_old_notes\60-percent-idea.txt): the programme's 6.1K-unit bench
	-- game on a headless engine, ALONE on the machine for its measured window (the operator's ruling of 30 Sep 2026: clean
	-- frame times matter more than the added run time). It requests speed 20 and pauses at frame 1 until the wrapper
	-- writes 'chk3-go.txt' into its write dir - every other leg has exited by then (the external-wait pattern: the event
	-- releases it, the loud fail-safe below only ends a stall); then the pacing rule (GameServer.cpp:934-961, wantedCpuUsage
	-- 0.60) sets the speed. '/luarules bench_start' (a chat command over the net) at 240 arms the bench gadget, which spawns
	-- the 6.1K units sharp at 300 (it lands by 299 under the lead bound). From 240 on every sim frame's times are kept raw
	-- (3 Oct 2026, the operator's ruling 66: the WHOLE frame, not only this callin's part of it): the frame's own start
	-- (Spring.GetFrameTimer(true): Game.cpp SimFrame's lastFrameTime, stamped before the Lua GC, UpdatePreFrame and every
	-- Lua GameFrame callin - whole milliseconds), this callin (Spring.GetTimerMicros) and GameFramePost (after the unit
	-- updates, before the frame ends; Spring.GetTimerMicros) - all relative to two bases taken at one millisecond tick at
	-- frame 239's GameFramePost (see there) - and written to chk_pace.txt at the quit ('pace <f> <frame start ms>
	-- <callin ms> <end ms> <game speed>', hex float32). The game speed (3 Oct 2026, the operator's ruling 69) is
	-- Spring.GetGameSpeed's second value, gs->speedFactor: the speed the server last set (it re-sets it every 2 s from the
	-- load, GameServer.cpp:948-952, and sends 30 x that speed frames a second, :2669-2672; NetCommands.cpp:405), read at
	-- this callin, so the time the frame had is 1000 / (30 x it) ms. MEASURED (tools/sim-phases, runs 20261003-024632 / 024749): the part before
	-- this callin is ~1.9 ms a frame (sd 0.7, max 6: the GC up to 4, the other gadgets' GameFrame up to 3); without it
	-- the share read 0.53-0.54 against the whole frame's 0.60-0.61. The wrapper keeps that file beside the run (never
	-- digested) and applies the operator's rule to a fixed window (Write-PaceStream).
	-- Nothing else of the checker runs here: no records, no phases, no busy loop, no input.
	if PACE_LEG then
		if f == 1 then sendToHost('setspeed 20'); sendToHost('pause'); pace.state = 'waiting'; pace.t0 = Spring.GetTimer(); out('#B PACEPERLEG 0'); out('pace leg'); flush() end
		if f == PACE_START then sendToHost('luarules bench_start') end
		if f >= PACE_FIRST and pace.msBase then
			pace.cur = { f = f, s = Spring.DiffTimers(Spring.GetFrameTimer(true), pace.msBase, true),
				g = Spring.DiffTimers(Spring.GetTimerMicros(), pace.usBase, true, true), p = select(2, Spring.GetGameSpeed()) }
		end
		return
	end
	-- pl (25 Sep 2026): the player leg runs at speed 1 from the start (as gui2) and takes none of the normal legs' inputs
	-- below; its holds and the dips before them go here (the gui2 hold machine in Update serves every capture leg)
	if PL_LEG then
		if f == 1 then sendToHost('setspeed 1') end
		return
	end
	if f == 1 then sendToHost('setspeed 20') end
	-- B8 / B16 floors (review rows 51 and 69; the operator's ruling 33, 1 Oct 2026): speed 1 over the overlay's own frames,
	-- 1200-4400 (ruling 40, the same evening: 1870-4100 gave 2289 overlay updates, 89.9 %; the gui leg draws ~31 times a
	-- second at speed 1, so the overlay's 3200 frames give ~3300). The floors
	-- need the gui leg's draws (chk3_oracle_ui.lua: its overlay updates and preview walks run once per draw, and the leg
	-- draws ~10 times a second while it sims behind a speed-20 server, ~45 at speed 1), but a speed change is a
	-- USER_SPEED net message and the NET record is compared across h1/h4/h32/gui, so every host leg sends the same two
	-- (the clients receive hc's): the record stays as it is. Never on the sv leg (it starts at 4260), gui2 (its game ends
	-- at 1050), the second game (760) or the pace and player legs (returned above).
	if f == 1200 then sendToHost('setspeed 1') end
	-- 2 Oct 2026 (ruling 58): to 4480 - with the window's whole 1200-4400 at speed 1 B8 counted 2981 (94.93 %, run
	-- 20261002-172606); 80 more frames at ~0.93 updates per frame put it ~2 % above the floor (the overlay off at 4480 too)
	if f == 4480 then sendToHost('setspeed 20') end
	-- R1-031 (7 Sep 2026): the 'sv' leg starts from the f=4260 savegame and never sees f=1.
	-- 2 Oct 2026 (review row 51, the operator's ruling 58): sent on the sv leg only (INIT_FRAME > 0: this half started
	-- from the save) - on the other host legs it ended the B8 / B16 speed-1 window of 1200-4400 at 4261 (the overlay's
	-- last 139 frames at speed 20; counters run 20261002-114122: B8 2885 updates, 94.4 %).
	if f == 4261 and INIT_FRAME > 0 then sendToHost('setspeed 20') end

	-- C1 / W21 / W23: group churn over a dying army
	-- Cadence was f % 90 == 30: 18 cycles a run, MEASURED at only 245 CSelectedUnitsHandler::AddUnit
	-- calls per leg by engine-counter-gate.py. W4+W21 are 17 findings - the largest CRASH-P
	-- block - and 980 attempts per check catches a 1-in-1000 race just 62.5% of the time.
	-- The record-based figure had said 2369 and hid this. Nine times the cadence, same
	-- window, rotation divisors moved from 90 to 10 so the slice still advances per cycle.
	-- B6 / G01 (24 Sep 2026, gui2): ticks every six frames inside 121-170 and 241-290 over team 1's units (the
	-- spectator's full select), ONE group per tick over a ten-group cycle: the engine delivers one GroupChanged per
	-- group per main-loop iteration (GroupHandler.cpp:284-287), so a repeated group inside one iteration would
	-- coalesce and key the count on the batch size - a repeat needs a batch of 60 frames, beyond the lead bound (59).
	-- Each window ends 70 frames before its checkpoint, so every delivery lands in that block. Measured 25 Sep 2026:
	-- an every-frame churn over Gaia's population (ten groups per tick) moved the counts and the memberships under
	-- pauses. The floor is out of reach for this callin by construction; stated as such.
	-- 25 Sep 2026: on gui2 the churn and the queued-callin rule below take team 1's units on the transport strip only
	-- (x >= GUI2_STRIP_X; the strip is x 1200-1920). The four team-1 units of the 9q/9r captures (x <= 404) never join a
	-- group or a selection: 'group N' makes N the selected group (SelectedUnitsHandler.cpp:480) and a unit added to the
	-- selected group is selected with it, so the unit created inside the hold's stepped frame was selected - its red
	-- range ring in the 9r view - only when the hold landed in 271-276 (measured: landing 272 'view 9r at A,C,X',
	-- landing 268 'A,C'), and its group-5 join counted only for a landing inside the window.
	local gui2Churn = GUI2_LEG and ((f >= 121 and f <= 170) or (f >= 241 and f <= 290)) and (f % 6 == 1)
	if gui2Churn or (not GUI2_LEG and f >= 120 and f % 10 == 0 and f <= 1740) then
		-- 27 Sep 2026: the view is put on team 1 by the checker at the churn's first tick, BEFORE its first selection.
		-- Until now it reached team 1 through BAR's 'Spectate Selected' widget (gui_spectate_selected.lua: the selection's
		-- team, at the widget's first Update once 1.5 s of wall time have passed since its last switch) - at f=123-126 in
		-- fourteen pinned and paused runs of 26-27 Sep - and the churn groups through the VIEWED team's handler
		-- (LuaUnsyncedCtrl::SetUnitGroup takes uiGroupHandlers[gu->myTeam]; CGroup::AddUnit refuses a unit of another
		-- team), so every tick before that switch grouped nothing: gid 0 at 121 never delivered, and the switch's frame
		-- decided the rest. Measured: pin b3d's paused check (runs-v3/20260927-011041-check, the process suspended
		-- 1372 ms at console frame 120) had the switch at f=132 - the widget's first Update after the tick at 121 came
		-- only then - so gid 1's tick at 127 grouped nothing and '#B EVNET 240' lost both 'GroupChanged 1' lines. The
		-- checker's 'specteam 1' runs at once (Spring.SendCommands -> SpecTeamActionExecutor), and the widget's later
		-- switch to the same team is a no-op with no event (UnsyncedGameCommands.cpp:1145-1146), so the PlayerChanged
		-- count keeps its value. The view stays on team 1 until the checker's own switch at 640.
		if gui2Churn and f == 121 then sendToHost('specteam 1') end
		local units = gui2Churn and gui2StripUnits() or (Spring.GetTeamUnits(0) or {})
		-- A3F015 / W4 (2 Sep 2026): team 0 is team-dead by ~f=910 (com-death after
		-- the f=900 kill-selected), so churn-over-team-0 selected nothing past
		-- f=910 and every f>=900 selection fault sat on dead content. Fall back to
		-- team 1 (alive until the f=1250 endgame kill) so selections keep running
		-- over the f=960 recycle wave's recycled-id spawns and over units that die
		-- selected at f=1140/1250. Behavior before team 0's death is unchanged.
		-- (25 Sep 2026: never on gui2 - before the strip exists at 150 the fallback would take the four 9q/9r units into
		-- the ticks' groups and a later 'group N' would select them at a net-timed capture; an empty strip = no tick)
		if #units == 0 and not gui2Churn then units = Spring.GetTeamUnits(1) or {} end
		if #units > 0 then
			local slice = {}
			local start = gui2Churn and ((math.floor(f / 6) % 8) * 12) or ((math.floor(f / 10) % 4) * 12)
			for i = 1, 24 do slice[#slice + 1] = units[((start + i - 1) % #units) + 1] end
			Spring.SelectUnitArray(slice)
			-- SendCommands('group N') did not raise GroupChanged (measured 0);
			-- SetUnitGroup mutates the container the finding is about.
			local gid = gui2Churn and (math.floor(f / 6) % 10) or (math.floor(f / 10) % 3)
			for i = 1, math.min(#slice, 12) do
				if Spring.ValidUnitID(slice[i]) then Spring.SetUnitGroup(slice[i], gid) end
			end
			-- C2 (2 Sep 2026): factories sit at team-list positions the 0..59
			-- slice rotation never reaches - measured: the armlab (id 12008 that
			-- run) appeared in NO grp line - so the factory-birth auto-add path
			-- (AutoAddBuiltUnitsToFactoryGroup/SelectedGroup, enabled in the leg
			-- configs the same day) had no grouped factory to fire on. Group the
			-- labs into the tick's gid before the hotkey selects it, so births
			-- inherit membership and, while gid is selected, the selection.
			local labdef = UnitDefNames and UnitDefNames['armlab']
			if labdef then
				for _, lu in ipairs(Spring.GetTeamUnitsByDefs(0, labdef.id) or {}) do
					Spring.SetUnitGroup(lu, gid)
					-- C2 robustness (2 Sep 2026): Factory.cpp:263 inherits the
					-- factory's group ONLY when the buildee ALREADY has one, so
					-- group the under-construction buildee each tick. On the
					-- old smaller team list the slice rotation happened to do
					-- this; the A5-era larger list pushed buildees past
					-- position 59 and the C2 broken build went exit-0 in the
					-- post-D5 sweep until this fix.
					local b = Spring.GetUnitIsBuilding(lu)
					if b then Spring.SetUnitGroup(b, gid) end
				end
			end
			Spring.SendCommands('group ' .. tostring(gid))
			if not GUI2_LEG then   -- N05 (see n05seen above)
				local nd = 0
				for id in pairs(n05seen) do if not Spring.ValidUnitID(id) then nd = nd + 1; n05dead[nd] = id end end
				for i = nd + 1, #n05dead do n05dead[i] = nil end
				if nd > 0 then
					local sorted = {}
					for i = 1, nd do sorted[i] = n05dead[i] end
					sort(sorted)
					-- fifth step (1 Oct 2026, the operator's ruling 36): the retired ids through two of the engine's three ways into
					-- the selection, each with its own read. The Lua select - Spring.SelectUnit (LuaUnsyncedCtrl.cpp:1515, its own
					-- function: the selection cleared, then the one unit the id answers; none on the base) - of the lowest retired
					-- id, read as 'lsel'; the standing selection put back as it was before the Lua select (4 Oct 2026, below);
					-- then the shift-add - Spring.SelectUnitArray(t, true), TableSelectionCommonFunc's append form - of
					-- every retired id, read as 'sel'. A retired id either of them answers is left in the raw set; the engine's next
					-- command layout (CSelectedUnitsHandler::GetAvailableCommands) dereferences the empty slot, so on this engine
					-- the exit code is the arm that fires and these reads are the record written before it. The drag-select
					-- (HandleUnitBoxSelection) takes no id - its candidates are the live team lists at the release - and has no
					-- way to answer a retired unit; the ui oracle's box record stands for it as it is.
					-- 4 Oct 2026: the standing selection is kept by the step. The Lua select clears it, and 'group gid' alone put it
					-- back only while the group had units (CGroupHandler::GroupCommand returns on an empty group; SelectGroup
					-- clears and inserts the group's units directly): after team 0's death (~910) the groups are empty, so from
					-- 1 Oct (be5353b1) the ticks ended with the slice's first unit selected instead of the slice - 'selcount 1'
					-- in every L block 1020-3960 for 11-24 before - and the selection faults that act on the churn's selections
					-- after 900 had nothing to act on (A3F015-fresh-selection-entry-erased exit 0 in the 4 Oct sweep). Now the
					-- selection read before the Lua select is added back right after the 'lsel' read (Spring.SelectUnitArray's
					-- append form: on the base the Lua select of a retired id has just left the selection empty, so this is the
					-- standing selection again) and 'group gid' follows: while the group has units SelectGroup ends the step as
					-- before (the group selected, selectedGroup = gid); on an empty group it does nothing and the standing
					-- selection stays. The append form, not the replace form: the replace form clears first, and on
					-- N05-lua-select-answers-retired-id it took the answered retired id out of the raw set before the next
					-- consumer (GetDefaultCmd, the crash arm) could reach it - the build ran to the end (run 20261004-060836-check).
					local standing = Spring.GetSelectedUnits() or {}
					Spring.SelectUnit(sorted[1])
					local lsel = Spring.GetSelectedUnits() or {}
					sort(lsel)
					Spring.SelectUnitArray(standing, true)
					Spring.SendCommands('group ' .. tostring(gid))
					Spring.SelectUnitArray(n05dead, true)
					-- second step (1 Oct 2026): the tick's own evidence - the retired ids it append-selected and the engine's
					-- selection right after (the raw id set; a fault that answers a retired id leaves it in there)
					local after = Spring.GetSelectedUnits() or {}
					sort(after)
					-- (third step: not past the game's END read - the second game's tick at 790 is in the drained frames, net-timed)
					-- (fourth step: kept for the checkpoint's own block below, never written into an open block)
					if f <= END_FRAME then n05n = n05n + 1; n05lines[n05n] = fmt('n05 %d dead %s lsel %s sel %s', f, concat(sorted, ','), concat(lsel, ','), concat(after, ',')) end
				end
				for i = 1, #slice do if Spring.ValidUnitID(slice[i]) then n05seen[slice[i]] = true end end
				if Spring.ValidUnitID(slice[1]) then Spring.SelectUnitArray({ slice[1] }, true) end
			end
		end
		-- N05, fourth step (1 Oct 2026): the ticks' record as a per-leg block at every checkpoint frame up to the END read
		if not GUI2_LEG and f % 60 == 0 and f <= END_FRAME and f >= 120 and not afterRequest(f) then
			out(fmt('#B N05PERLEG %d', f))
			for i = 1, n05n do out(n05lines[i]) end
			n05lines, n05n = {}, 0
		end
	end
	-- B6 / G01 floor (review row 22; the operator's ruling 33, 1 Oct 2026): the race trigger of this class is a group-handler
	-- update (CGroupHandler::Update, once per sim frame from CGame::SimFrame, Game.cpp:1735) delivering two or more changed
	-- groups; the churn's ticks give 88 per leg (counters_20260930-222150.txt). Here one team-0 unit - the first alive one in
	-- the team list - moves between groups 8 and 9 on every frame of 121-899 (team 0's commander dies at ~900): the old
	-- group and the new one are both changed in that frame's update, two deliveries ('GroupChanged 8' / '9') per frame on
	-- every leg that runs the churn (~780 per host leg, ~4900 over the seven legs that carry the record). Groups 8 and 9 are
	-- never a tick's gid (0-2 here), so no 'group N' hotkey selects the unit by this; the move runs after the tick, so a
	-- tick's SetUnitGroup and its 'group gid' selection are as before. Per sim frame, no net timing. Not on gui2 (its ticks
	-- cycle the gids 0-9 and its game is 1050 frames) nor the second game (its team 0 is the reading AI's, review row 97);
	-- the player and pace legs returned above.
	if not GUI2_LEG and not SECOND_GAME and f >= 121 and f <= 899 then
		local tu = Spring.GetTeamUnits(0) or {}
		for i = 1, #tu do
			if Spring.ValidUnitID(tu[i]) then Spring.SetUnitGroup(tu[i], 8 + (f % 2)); break end
		end
	end

	-- (30 Sep 2026, review row 62: not on gui2 - it records no checkpoint after 360, so this selection had no record there
	-- and only replaced the c2select scene's selection of 445 before its hold at 471; the ring stood in 12 of 23 captures)
	if f == 465 and not GUI2_LEG then   -- C3 synthetic picking / box-select
		local units = Spring.GetTeamUnits(0) or {}
		local slice = {}
		for i = 1, math.min(#units, 40) do slice[i] = units[i] end
		Spring.SelectUnitArray(slice)
	end

	-- Rule M: no emitted string may match a stock dispatcher or handler token
	-- (cheat-impact.md).  Reserved prefix, checked at dev time.
	-- C8 (measured 2 Sep 2026): the four wait variants are commands of the local
	-- player's SELECTION - CSelectedUnitsHandler::GiveCommand hands them to
	-- waitCommandsAI (SelectedUnitsHandler.cpp:239-257), which places and releases
	-- the keyed CMD_WAIT through NET commands (WaitCommandsAI.cpp:434-456). Issued
	-- from the L view at f=420 they landed on latency-timed frames and the control
	-- check diverged from its own baseline in all four legs from EV 480 (the
	-- ordered hovers/AA bots were the first 24 u lines to differ). Net-timed orders
	-- cannot be baseline content, so C8 stays uncoded; Spring.GiveOrderToUnit never
	-- reaches waitCommandsAI, which is why the old synced orders recorded nothing.
	if f == 570  then sendToHost('say chkora:chat') end
	-- D1 (reviewer table, reopened 25 Sep 2026): the /luarules and /luagaia handler's non-chat branches. 'ucallins'
	-- removes and re-adds this half's event client (SyncedGameCommands.cpp:365-380, cheats on in this setup): sent
	-- twice in the same frame on every frame of 1801-1860 the stock engine shows no change; a candidate that edits the
	-- event lists off the main thread, or drops the client on the way, loses deliveries. 'luagaia reloadunsynced'
	-- rebuilds LuaGaia's unsynced half (51 bytes in BAR; no BAR gadget reloads) once at 1901. The luarules reload
	-- itself is not sent: BAR's cmd_idle_players.lua cannot reload and the reference engine crashes (measured 24 Sep).
	-- (25 Sep 2026: the 1801-1860 pairs are sent by the WIDGET, chk3_oracle_ui.lua - measured in a paused check, a
	-- suspension inside the window let the server's frame boundary fall between a pair's two sends, this half's event
	-- client stayed removed for a frame, its GameFrame never ran and that frame's sends were lost: 48 id54 packets
	-- short. LuaUI is not the toggled client, so its sends come every frame whatever the toggle does here.)
	if f == 1901 then sendToHost('luagaia reloadunsynced') end
	-- B7 / C2-DIRECT: the switches, late and isolated. 'cheat' TOGGLES (SyncedGameCommands.cpp CheatActionExecutor),
	-- so only a host sends it (sendToHost is a no-op on the client legs; the pair's client gets it from the server);
	-- god mode 3 = both bits, dev Lua and edit defs on. 'nohelp' is never sent: it makes Spring.SendCommands a no-op
	-- (LuaUnsyncedCtrl.cpp:516) and would silence the quit itself. Read by the 'dg' columns from f=4620 (dgLine).
	-- 'cheat 1', not 'cheat': the bare word TOGGLES (measured 24 Sep 2026: cheats were already on in this setup, the toggle
	-- turned them off at f=4513 and the three switches were refused, "cannot be executed (cheats required)")
	if f == 4501 then sendToHost('cheat 1'); sendToHost('godmode 3'); sendToHost('devlua 1'); sendToHost('editdefs 1') end
	-- TEAMCHANGED delivery half (R1-053, 4 Sep 2026). The callin is raised only by the
	-- NETMSG_ALLIANCE handler (NetCommands.cpp:1389-1430): it sets the relation, stops
	-- units attacking the newly allied allyteam, logs a console line and raises
	-- TeamChanged(sender's team). The synced Spring.SetAlly at f=345 does not raise it.
	-- '/ally 2 1' re-asserts the 0<->2 relation SetAlly already made, and allyteam 2
	-- (team 2 only) is dead by f=360, so the synced side of the message is a no-op on
	-- whatever frame it lands (about 400 frames later at setspeed 20). The executor
	-- (UnsyncedGameCommands.cpp:1228-1267) refuses spectators and FixedAllies, so the
	-- start script sets FixedAllies = 0 and the send happens at f=400 while team 0 is
	-- alive (it dies in the 961-1020 window). The widget records the delivery in the
	-- per-leg block, which compares content and count and not the landing frame. An
	-- earlier attempt sent it at f=990 inside team 0's death window and wrongly
	-- concluded the callin was unreachable.
	if f == 400 then sendToHost('ally 2 1') end
	if f >= 600 and f < 620 then
		-- frame-stamped: the liveness report found 20 RecvLuaMsg records carrying
		-- ONE distinct value, i.e. a constant field resting on its count alone.
		-- Stamping the send frame makes the payload itself a live term.
		if not CLIENT_LEG then Spring.SendLuaRulesMsg('chkora:ping:' .. tostring(f)) end
		-- SendLuaRulesMsg reaches the GADGET's RecvLuaMsg, not the widget's - the
		-- L stream recorded RecvLuaMsg = 0 until this was added.
		Spring.SendLuaUIMsg('chkora:uiping:' .. tostring(f))
	end
	if f == 630 then
		local big = {}
		for i = 1, 4000 do big[i] = i end
		pcall(function() Script.LuaUI.chkora_xcall(unpack(big)) end)
	end

	-- H1 / W9.  aikill does NOT need cheats (singlePlayer clause,
	-- UnsyncedGameCommands.cpp:885), so AI lifecycle stays available in both phases.
	--
	-- The 250-frame gap to KillTeam(2) at f=850 is NOT slack for its own sake.
	-- fault-triggers.md exclusion #17: the BASE engine access-violates in
	-- CEngineOutHandler::DestroySkirmishAI if a team is killed while its AI is still
	-- alive. v2 guarded that with 10 frames at 1x speed. MEASURED here (run
	-- 20260827-024102): at ~4x, a 30-frame gap was not enough - `aikill` is
	-- NET-delivered, so its wall-clock latency is unchanged while 30 sim frames now
	-- pass ~4x faster, and the h32 leg (fastest to load, so least wall-time in hand)
	-- crashed on the main thread at f=874. The guard must be sized in WALL time, not
	-- frames, so it scales with the speed profile.
	if f == 600  then sendToHost('aikill 2') end
	-- The AI half of the C2 finding (26 Sep 2026): the checker's reading AI (ChkAI, tools\chkai: the engine's NullAI plus
	-- getSelectedUnits / Unit_getGroup / getGroups at fixed frames, logged as a 'chkora:ai' console line the UI oracle
	-- records) lives in the SECOND game's start script on team 0 (chk3-run.ps1 writes the section beside the NullAIs'),
	-- created at load like them. It was first attached here at 601/603 with 'aictrlbynum' + 'aicontrol 0 ChkAI 0.1' and
	-- read at 700-880: the attach and the reads worked (26 Sep 2026, ten lines on gui and h1), but the base engine then
	-- CRASHED at 990 in EOH::DestroySkirmishAI when BAR's commander-ends rule killed team 0 with the AI alive - the fault the
	-- 250-frame gap above guards against - and an aikill of the AI in time is a second net-timed transition with no room
	-- for a wall-time guard between the last AI-record sample (540) and that death. The AI reads at the start of the sim
	-- frame, before the Lua GameFrame callins (Game.cpp SimFrame: eoh->Update() first), so a read at F sees the group
	-- churn's state of its tick F-10: a different 24-unit slice of team 0 at every read, each unit's group cycling every
	-- 40 frames.
	if f == 1170 then sendToHost('aireload 1') end

	-- DumpState windows.  Requires cheats, which the synced half enables at f=730.
	-- TWO windows, not three. The old 780 and 825 windows were 45 frames apart and
	-- both landed in plain dense combat - genuine redundancy, not coverage, and each
	-- window re-emits DumpState's 2MB model block (DumpState.cpp:364 + 224-230).
	-- Dropping one cut the artifacts by a third and the wall time with it.
	-- 855 is placed deliberately: immediately after KillTeam(2) at f=850, so the E
	-- view captures the team-death cascade rather than more of the same combat.
	if f == 855 then Spring.SendCommands('dumpstate 855 858') end
	if f == 1320 then Spring.SendCommands('dumpstate 1320 1323') end

	if f == 1400 then Spring.SendCommands('luaui reload') end

	-- J1.  The unpause MUST be wall-clock keyed: GameServer.cpp:2648 gates frame
	-- generation on !isPaused, so no GameFrame fires while paused and there is no
	-- sim frame to key on.  f=510 sits mid-block in the 480-540 checkpoint so the
	-- GamePaused lines land in the same block on every leg.
	if f == 510 then
		sendToHost('pause')
		pauseAt = Spring.GetTimer()
	end

	-- 8x (16 Sep 2026): luarules delivery into the UNSYNCED handler. 'luarules <msg>' is redirected as
	-- a synced command (UnsyncedGameCommands.cpp:4260 RedirectToSyncedActionExecutor -> NETMSG_CCOMMAND,
	-- NetCommands.cpp:1441 -> SyncedGameCommands.cpp:397 handler->GotChatMsg -> LuaHandleSynced.h:185,
	-- synced || unsynced). The synced half claims nothing (no BAR gadget defines GotChatMsg and the
	-- 'chkora:' word matches no chat action), so every message reaches gadget:GotChatMsg below. Sent
	-- from the host legs only, recorded on every receiving leg in '#B CHATPERLEG all' (Shutdown). The
	-- cadence starts at f=2400, past the rejoining client's default rejoin (measured f=941-1428), and
	-- the end marker goes at f=4500, 300 frames before END so it lands before the quit (the net
	-- latency measured on the J1 pause is ~30 frames at 20x).
	-- 18 Sep 2026: one send on EVERY frame 2400-4499, sized to the project's rule for chance-dependent
	-- triggers (README-v3.md, race-detection-floor.py): P = 1-(1-p)^M at p = 1e-3 must reach 95 % per
	-- check, M = deliveries the engine performs across h1/h4/h32/gui. The 16 Sep cadence (every 60th
	-- frame, 35 sends + the marker = 36 per leg, 144 per check) gave 13 %; 2100 + 1 = 2101 per leg,
	-- 8404 per check, gives 99.98 %. The chat record is one line per delivery, so its count tracks M.
	if f >= 2400 and f <= 4499 then sendToHost('luarules chkora:8x:' .. tostring(f)) end
	if f == 4500 then sendToHost('luarules chkora:8x:end') end

	-- 9q / idea 2 (16 Sep 2026): previous transform saved at the wrong phase. The pause is net-timed and the
	-- teleport it opens is a synced write, and the sync checksum hashes the STREAM of synced writes:
	-- MEASURED 16 Sep 2026 (runs-v3/20260916-141843-check against its baseline), with one dip to
	-- speed 1 the pause landed at f=3004 on h1/h32 and f=3005 on h4/gui, every recorded block was
	-- identical and the gui leg still failed on its 'NETPERLEG 33' digest alone. A dip to 0.1 held the
	-- landing at 3001 on an idle host only: under sweep load it landed at 3002 and 3003 once each in 172 runs.
	-- 18 Sep 2026: the test runs on the gui2 leg ONLY (see the synced half at the former 'q9-units' phase for
	-- the measurements): its own pair is created at f=120, the pause is sent at f=246, after the last sync
	-- response gui2's net record keeps (f=240, wrapper netFrameBound 260) and before the next checkpoint (f=300);
	-- the pause lands within the local server's lead over its client (measured 262-275 over eleven runs) and no
	-- record keys on the landing frame: the hold's records key on its name, the checkpoints after it see the
	-- settled state. No speed dip is used. The normal legs run no pause here any more.
	if GUI2_LEG and f == 246 then
		sendToHost('pause')
		q9u.state = 'pausing'
		q9u.t0 = Spring.GetTimer()
	end

	-- items 3/4/5 (16 Sep 2026), gui2 only: speed 1 from the start, a dip to 0.1 before each capture hold's pause so the
	-- pause lands inside one frame interval (the 9q lesson above; the 9q hold itself needs none, see above), hold 'spawned'
	-- at f=101 (after the f=90 warp-in and the f=30 spawn), the populations at f=110 and f=170 (synced half), the holds at
	-- f=126 and f=246, quit at f=360 (ChkQuitFrame; 260 until 18 Sep 2026, see the wrapper's leg table).
	if GUI2_LEG then
		if f == 1   then sendToHost('setspeed 1') end
		-- MEASURED 16 Sep 2026: the game paralyses every start unit until Game.spawnWarpInFrame (= 90, common/constants.lua:49,
		-- game_initial_spawn.lua:730-735) and the minimap widget pulses a stunned unit's icon on the wall clock, so the
		-- first hold sits after that frame; the first population (f=110), the 9q pair (f=120), the hold 'grown' (sent at f=126,
		-- ~3600 units, the widget draws), the second population (f=170) and the 9q hold (sent at f=246, ~8000 units, the engine
		-- draws) follow; the game quits at f=360 (ChkQuitFrame). Frames 261-360 run no gui2 phase: they exist so the
		-- net record's bound (260) sits 100 frames below the quit, as on every leg (wrapper, NetFrameBound).
		if f == 95  then sendToHost('setspeed 0.1') end
		if f == 101 then sendToHost('pause'); g2.hold = { name = 'spawned', state = 'pausing', t0 = Spring.GetTimer(), draws = 0, after = 'setspeed 1' } end
		-- B18 / N08 (25 Sep 2026): after the synced half's game over at 400 (see 'gui2-endgame'): speed 1 from 420; the
		-- widget clicks the stock awards panel's 'Show Graphs' button at 480 (the panel closes and the engine's end-game
		-- graph box shows) and the box's 'Team stats' tab at 520 (the graph over its paper texture); the frame held at
		-- 720 (dip 714), ten seconds of wall time after the game over for the stock screens to settle, captured from
		-- outside as 'endgraph'; the quit at 820 (ChkQuitFrame). The widget's cursor moves keep the stock autoquit off.
		-- (25 Sep 2026: +360 with the game over at 760, see the synced half)
		if f == 830 then sendToHost('setspeed 1') end   -- (26 Sep 2026: +50, the game over at 810; the block shortened, see the widget)
		-- (seventh form: the hold at 980, 220 frames after the game over - the stock screens are clicked at the fixed frames
		-- 920 / 945 / 960, see chk3_oracle_ui.lua; the quit at 1040, before the frames
		-- ~1054-1076 where LuaUI ran out of memory in BAR's team-death waves in every run that held the frame at 1020 or
		-- later - MEASURED 25 Sep 2026, four solo runs; the original design quit 420 frames after its game over)
		if f == 1014 then sendToHost('setspeed 0.1') end
		-- rt freeze (review row 77, 30 Sep 2026; gui4's 'rt freeze' set until then): the hold's second capture 'c2freeze' - the
		-- end-game box put away ('endgraph 0', EndGraphActionExecutor: enabledMode 0 skips CEndGameBox::Draw), the paused
		-- draw's offset 0.5, the camera on the plate unit (alternating every frame), and one Lua message sent and processed
		-- while held before the marker. The base saves the previous transform only at a frame's start (Game.cpp:1752), so
		-- the unit draws at the midpoint A; a drawing copy republished on a network message (previous = current) draws it at
		-- an endpoint. After frame 900, the build's gate, on a held frame instead of gui4's live draws.
		-- (1 Oct 2026: the release quits the leg - 'quit', see holdAfter; ChkQuitFrame 1050 is the backstop)
		if f == 1020 then sendToHost('pause'); g2.hold = { name = 'endgraph', state = 'pausing', t0 = Spring.GetTimer(), draws = 0, after = 'quit', second = 'c2freeze', secondMsg = 'chkora:c2:freeze' } end
		-- B11 / C2-VIEW (25 Sep 2026): eight holds between the records' cut (360) and the game over (700), each on the
		-- player leg's pattern (a dip to 0.1 six frames before the pause) with the draw's interpolation offset held at
		-- 0.5 (Game.cpp:1341: the offset of a paused draw is the video-capturing offset); the camera moves 30 frames
		-- before each hold; the shield hold takes one single step with the power change armed (the 9q pattern). The
		-- spectator's view goes to team 3 with full view off at 600 for the icon hold and comes back at its release.
		-- (25 Sep 2026, second form: the camera 45 frames before a hold, the dip 30 before - MEASURED on the first solo,
		-- every command after the first hold landed 22-23 frames late at speed 20, the server's lead over the client;
		-- at speed 0.1 the lead shrinks to a frame - and the holds 50 apart; a hold still up when the next is due is a
		-- loud line, never a silent overwrite)
		-- review row 62, third form (1 Oct 2026): speed 0.1 from 400 through the two selection holds (see C2H)
		if f == 400 then sendToHost('setspeed 0.1') end
		for hf, name in pairs(C2H) do
			if f == hf - 45 or f == hf - 15 then c2Camera(name) end   -- (26 Sep 2026: and again at hf-15 - the icon hold's release commands land over a set at 675)
			if f == hf - 30 then sendToHost('setspeed 0.1') end
			if f == hf then
				if g2.hold and g2.hold.state ~= 'done' then
					Spring.Echo('chkora:c2 hold-collision ' .. name .. ' behind ' .. tostring(g2.hold.name))
				else
					sendToHost('pause')
					Spring.SetVideoCapturingMode(false); Spring.SetVideoCapturingTimeOffset(0.5)
					-- (fourth form: 0.1 kept through 420-522. 4 Oct 2026: that note had been put on the line before the 'step' field
					-- (05bceefa, 2 Oct), which commented the field out - the c2shield hold armed no single step and its record read
					-- the undrained shield ('shield omitted=1,00f8c045 explicit=1,00f8c045' in every baseline since; 0,00000000 before),
					-- so C2-view-explicit-shield-read-per-frame-cache ran green in the 4 Oct sweep)
					g2.hold = { name = name, state = 'pausing', t0 = Spring.GetTimer(), draws = 0, after = (name == 'c2plate' or name == 'c2select') and 'setspeed 0.1' or 'setspeed 20', c2 = true,
					            step = (name == 'c2shield') and 'chkora:c2:shield' or nil,
					            -- rt back (review row 75, 30 Sep 2026; gui4's 'rt back' set until then): the 770 hold's second capture
					            -- 'c2back' shows the plate scene's unit, which alternates between z and z + 2 d every frame (364-810),
					            -- at the paused draw's offset 0.5 - the midpoint A on the base, an endpoint when the previous transform is
					            -- older than the frame start (Game.cpp:1752 saves it at the frame's start; WorldObject.h:67 mixes it).
					            -- After frame 600, where gui4 read it per live draw; a held frame decides it by construction.
					            second = (name == 'c2selfd2') and 'c2back' or nil }
				end
			end
		end
		if f == 640 then sendToHost('specfullview 0'); sendToHost('specteam 3') end
		-- (fifth form: the sun overhead from 362 - the turret's shadow, along x-northwest, fell onto an endpoint anchor
		-- of the plate scene; under it now. The captures before 362 are taken by then; the end-game box is a screen.)
		if f == 362 then Spring.SetSunDirection(0, 1, 0) end
		-- MEASURED 17 Sep 2026: after 3555 units are created in one frame the client stalls and the next commands queue
		-- behind it (a pause sent at f=131 landed on 145 and 151), so every hold has a quiet window of 40+ frames after
		-- its population and the next population comes only after the hold: 110 -> hold ~126-160 -> 170 -> hold ~246-280.
		if f == 120 then sendToHost('setspeed 0.1') end
		if f == 126 then sendToHost('pause'); g2.hold = { name = 'grown', state = 'pausing', t0 = Spring.GetTimer(), draws = 0, after = 'setspeed 1' } end
		-- 18 Sep 2026: the 9q pause (above) went out at f=206 behind a dip at f=200, and landed at 225-229: the dip queued
		-- behind the stall of the 8000-unit spawn at f=170 and reached the server too late to hold the landing, and every
		-- ID 33 checksum after the landing moved with it. A dip sent at f=171 held it in nine of ten wall time variance runs
		-- and not the tenth. The pause now goes out at f=246, after the last kept sync response, and needs no dip (see the
		-- 9q gate above). It holds, steps, records, is captured and restores speed 20.
	end
end

-- the 60% leg: the wait at frame 1 for the wrapper's marker (see paceFrame in GameFrame), polled every 0.5 s; the fail-safe
-- (10 minutes: the other legs take about four) ends a stall loudly - a 'pace TIMEOUT' line in the raw file digests as
-- its own FAIL
local PACE_WAIT_FAILSAFE = 600
local function paceUpdate()
	if pace.state ~= 'waiting' then return end
	local now = Spring.GetTimer()
	if not pace.poll or Spring.DiffTimers(now, pace.poll) > 0.5 then
		pace.poll = now
		if VFS.FileExists('chk3-go.txt', VFS.RAW) then
			pace.state = 'running'; sendToHost('pause')
		elseif Spring.DiffTimers(now, pace.t0) > PACE_WAIT_FAILSAFE then
			Spring.Echo('chkora:pace-timeout waiting for chk3-go.txt')
			pace.n = pace.n + 1; pace.lines[pace.n] = 'pace TIMEOUT waiting'
			pace.state = 'running'; sendToHost('pause')
		end
	end
end
function gadget:GameFramePost(f)
	if not PACE_LEG then return end
	-- the bases (ruling 66): the millisecond clock read until it ticks, then the microsecond clock at once, so the two
	-- clocks' zero points sit at the same instant (to a few microseconds) and a frame start read in whole milliseconds
	-- lies in [s, s + 1) on the microsecond scale. Taken before frame PACE_FIRST starts: DiffTimers assumes its first
	-- timer is the later one (LuaUnsyncedRead.cpp, unsigned difference). At most a millisecond, outside the window.
	if f == PACE_FIRST - 1 and not pace.msBase then
		local t0 = Spring.GetTimer()
		local t1 = Spring.GetTimer()
		while Spring.DiffTimers(t1, t0, true) < 1 do t1 = Spring.GetTimer() end
		pace.msBase, pace.usBase = t1, Spring.GetTimerMicros()
	end
	local c = pace.cur
	if c and c.f == f then
		pace.n = pace.n + 1
		pace.lines[pace.n] = fmt('pace %d %s %s %s %s', f, g(c.s), g(c.g), g(Spring.DiffTimers(Spring.GetTimerMicros(), pace.usBase, true, true)), g(c.p))
	end
end
paceWrite = function()
	if not PACE_LEG then return end
	pcall(function()
		local fh = io.open('chk_pace.txt', 'a')
		if pace.n > 0 then fh:write(concat(pace.lines, '\n', 1, pace.n)); fh:write('\n') end
		fh:close()
	end)
	pace.lines, pace.n = {}, 0
end
function gadget:Update()
	if PACE_LEG then paceUpdate(); return end   -- the 60% leg: no busy loop, no hold machine
	if endRead then endReadStep() end   -- C1: the paused END read (see endRead)
	if lifeReq and lifeUpd == 0 then lifeUpd = 1; lifeN = lifeN + 1; lifeLines[lifeN] = 'lifecycle request-update' end   -- B5: the first Update after the request
	if pauseAt and Spring.DiffTimers(Spring.GetTimer(), pauseAt) > 0.25 then
		pauseAt = nil
		sendToHost('pause')
	end
	-- 8x: a busy workload that occupies the UNSYNCED LuaRules state on every Update (pure Lua, no
	-- engine call, nothing recorded). A candidate that hands GotChatMsg to another thread collides
	-- with this state in proportion to the time spent here.
	local w = 0
	for i = 1, 5000 do w = w + (i % 7) end
	-- 9q: the paused window, wall-clock driven (no GameFrame fires while paused). Host legs only.
	local st = q9u.state
	if st and st ~= 'done' then
		local paused = select(3, Spring.GetGameSpeed())
		if Spring.DiffTimers(Spring.GetTimer(), q9u.t0) > HOLD_FAILSAFE + 15 then
			-- lifecycle backstop, not a verdict: a stalled window unpauses and restores the speed; the
			-- missing '#B GUIPERLEG 9q' lines then fail the gui leg against its baseline. Loud on gui2 too.
			Spring.Echo('chkora:hold-timeout 9q backstop')
			if paused then sendToHost('pause') end
			sendToHost('setspeed 20')
			Spring.SetVideoCapturingTimeOffset(0)
			q9u.state = 'done'
		elseif st == 'pausing' then
			-- 1. pause, and observe it took effect
			if paused then q9u.state = 'paused'; Spring.SendLuaRulesMsg('chkora:9q:move') end
		elseif st == 'paused' then
			-- 2. the test unit went A -> B by synced message between frames; observe it acknowledged
			if q9u.moved and q9u.test then
				local x, _, z = Spring.GetUnitPosition(q9u.test)
				if x == Q9.bx and z == Q9.bz then
					-- 3. capture mode false, offset 0.5 before the render update; arm the reference move
					Spring.SetVideoCapturingMode(false)
					Spring.SetVideoCapturingTimeOffset(0.5)
					Spring.SendLuaRulesMsg('chkora:9q:arm')
					q9u.state = 'arming'
				end
			end
		elseif st == 'arming' then
			-- 4. singlestep once
			if q9u.armed then
				q9u.frame = Spring.GetGameFrame() or 0
				sendToHost('singlestep')
				q9u.state = 'stepping'
			end
		elseif st == 'stepping' then
			-- 5. stay paused; the readback is gadget:DrawWorld (gui), nothing to read headless
			if (Spring.GetGameFrame() or 0) > q9u.frame then
				q9u.draws = 0
				q9u.state = HEADLESS_LEG and 'recorded' or 'stepped'
			end
		elseif st == 'recorded' then
			if HEADLESS_LEG or not GUI2_LEG then
				sendToHost('pause')
				sendToHost('setspeed 20')
				Spring.SetVideoCapturingTimeOffset(0)
				q9u.state = 'done'
			else
				-- gui2 (16 Sep 2026): the held frame is also captured externally by the wrapper (items 3/4
				-- method). 17 Sep 2026: the same 0.4 s settle the other two holds have before their marker (the
				-- single step restarts the default pause screen's 0.12 s fade; measured captures at 74-96 ms after
				-- the step landed inside it and moved a dot's edge under load), then the marker, then paused until
				-- the wrapper's acknowledgement. The four world points go with the marker: the widget projects them
				-- to screen anchors the wrapper classifies the drawn units against (A, the AB midpoint, B; C, the CD
				-- midpoint, D)
				q9u.t2 = Spring.GetTimer()
				q9u.state = 'settling'
			end
		elseif st == 'settling' then
			if Spring.DiffTimers(Spring.GetTimer(), q9u.t2) > 0.4 then
				pcall(function() Script.LuaUI.chkora_cap('9q', Q9.ax, Q9.az, Q9.bx, Q9.bz, Q9.cx, Q9.cz, Q9.dx, Q9.dz) end)
				q9u.t2 = Spring.GetTimer()
				q9u.state = 'capturing'
			end
		elseif st == 'capturing' then
			local released = ackSeen('9q')
			if not released and Spring.DiffTimers(Spring.GetTimer(), q9u.t2) > HOLD_FAILSAFE then
				Spring.Echo('chkora:hold-timeout 9q')
				released = true
			end
			if released then
				if GUI2_LEG then
					-- B22 (24 Sep 2026): still held; a SECOND single step with the creation of the '9r' unit inside it
					-- (armed by synced message), then the widget moves the overhead camera over E and F, the same
					-- 0.4 s settle, then the second capture '9r' (A=M=B at E, C=N=D at F): the first draw of that unit
					Spring.SendLuaRulesMsg('chkora:9q:armcreate')
					q9u.state = 'arming9r'
				else
					sendToHost('pause')
					sendToHost('setspeed 20')
					Spring.SetVideoCapturingTimeOffset(0)
					q9u.state = 'done'
				end
			end
		elseif st == 'arming9r' then
			if q9u.armedCreate then
				q9u.frame = Spring.GetGameFrame() or 0
				sendToHost('singlestep')
				q9u.state = 'stepping9r'
			end
		elseif st == 'stepping9r' then
			if (Spring.GetGameFrame() or 0) > q9u.frame then
				pcall(function() Script.LuaUI.chkora_cam9r() end)
				q9u.t2 = Spring.GetTimer()
				q9u.state = 'settling9r'
			end
		elseif st == 'settling9r' then
			if Spring.DiffTimers(Spring.GetTimer(), q9u.t2) > 0.4 then
				pcall(function() Script.LuaUI.chkora_cap('9r', Q9.ex, Q9.ez, Q9.ex, Q9.ez, Q9.fx, Q9.fz, Q9.fx, Q9.fz, nil, nil, { { 'G', Q9.ex, Q9.ez - 40 } }) end)
				q9u.t2 = Spring.GetTimer()
				q9u.state = 'capturing9r'
			end
		elseif st == 'capturing9r' then
			local released = ackSeen('9r')
			if not released and Spring.DiffTimers(Spring.GetTimer(), q9u.t2) > HOLD_FAILSAFE then
				Spring.Echo('chkora:hold-timeout 9r')
				released = true
			end
			if released then
				-- B15 / N04 (25 Sep 2026): still held; a THIRD single step kills the '9r' unit reclaimed (dead, still in
				-- the drawer), the camera goes away (its draw flag drops to no-draw) and comes back (the flag returns:
				-- cus_gl4.lua re-adds its row from GetRenderUnitsDrawFlagChanged), a FOURTH single step deletes it
				-- (RenderUnitDestroyed: the row dropped), the same settle, then the capture 'n04' with the 9r measure
				Spring.SendLuaRulesMsg('chkora:9q:armkill')
				q9u.state = 'armingkill'
			end
		elseif st == 'armingkill' then
			if q9u.armedKill then
				q9u.frame = Spring.GetGameFrame() or 0
				sendToHost('singlestep')
				q9u.state = 'steppingkill'
			end
		elseif st == 'steppingkill' then
			if (Spring.GetGameFrame() or 0) > q9u.frame then
				-- review row 79 (30 Sep 2026, the death order): the frame after the kill, held - the unit is dead and not yet
				-- deleted (its UnitDestroyed callin delivered inside the step; the drawer keeps it until the deletion) - captured
				-- as 'n04kill' on the 9r measure before the camera nudge: 'view n04kill at A,C' on the base, C alone when a
				-- drawing is retired at the kill before the callin
				q9u.t2 = Spring.GetTimer()
				q9u.state = 'settlingn04kill'
			end
		elseif st == 'settlingn04kill' then
			if Spring.DiffTimers(Spring.GetTimer(), q9u.t2) > 0.4 then
				pcall(function() Script.LuaUI.chkora_cap('n04kill', Q9.ex, Q9.ez, Q9.ex, Q9.ez, Q9.fx, Q9.fz, Q9.fx, Q9.fz) end)
				q9u.t2 = Spring.GetTimer()
				q9u.state = 'capturingn04kill'
			end
		elseif st == 'capturingn04kill' then
			local released = ackSeen('n04kill')
			if not released and Spring.DiffTimers(Spring.GetTimer(), q9u.t2) > HOLD_FAILSAFE then
				Spring.Echo('chkora:hold-timeout n04kill')
				released = true
			end
			if released then
				pcall(function() Script.LuaUI.chkora_cam9r('away') end)
				q9u.t2 = Spring.GetTimer()
				q9u.state = 'nudgeaway'
			end
		elseif st == 'nudgeaway' then
			if Spring.DiffTimers(Spring.GetTimer(), q9u.t2) > 0.4 then
				pcall(function() Script.LuaUI.chkora_cam9r() end)
				q9u.t2 = Spring.GetTimer()
				q9u.state = 'nudgeback'
			end
		elseif st == 'nudgeback' then
			if Spring.DiffTimers(Spring.GetTimer(), q9u.t2) > 0.4 then
				q9u.frame = Spring.GetGameFrame() or 0
				sendToHost('singlestep')
				q9u.state = 'steppingdelete'
			end
		elseif st == 'steppingdelete' then
			if (Spring.GetGameFrame() or 0) > q9u.frame then
				q9u.t2 = Spring.GetTimer()
				q9u.state = 'settlingn04'
			end
		elseif st == 'settlingn04' then
			if Spring.DiffTimers(Spring.GetTimer(), q9u.t2) > 0.4 then
				pcall(function() Script.LuaUI.chkora_cap('n04', Q9.ex, Q9.ez, Q9.ex, Q9.ez, Q9.fx, Q9.fz, Q9.fx, Q9.fz) end)
				q9u.t2 = Spring.GetTimer()
				q9u.state = 'capturingn04'
			end
		elseif st == 'capturingn04' then
			local released = ackSeen('n04')
			if not released and Spring.DiffTimers(Spring.GetTimer(), q9u.t2) > HOLD_FAILSAFE then
				Spring.Echo('chkora:hold-timeout n04')
				released = true
			end
			if released then
				sendToHost('pause')
				sendToHost('setspeed 20')
				Spring.SetVideoCapturingTimeOffset(0)
				q9u.state = 'done'
			end
		end
	end
	-- 18 Sep 2026: a 'pregame' capture marker stood here from 16 Sep 2026, fired 2 s of wall time into the start
	-- countdown with no frame held; what it showed depended on whether the client had processed its own join by
	-- then (it had, by ~0.7 s, on this host; it had not, by 2 ms, on a slower-loading candidate), so it was a
	-- wall-clock record and it is gone. Every gui2 capture is now of a held frame, released by the wrapper's
	-- acknowledgement (the hold machine below and the 9q machine above).
	-- items 3/4: the gui2 hold machine. 'pausing' until the pause is observed, then 'holding': the capture marker
	-- 0.4 s into the hold, then paused until the wrapper's acknowledgement (ackSeen) or the loud fail-safe.
	-- (The GL-trace markers that stood here were removed with the tracer on 16 Sep 2026.)
	local h = g2.hold
	-- 1 Oct 2026: a hold whose 'after' is 'quit' ends the leg at its release (the marker-quit form) - the 1020 hold: a fixed
	-- quit frame overtook it on a slow machine (runs-v3/20260930-213642-check, the dip and the pause landing at 1040)
	local function holdAfter(hh)
		if hh.after == 'quit' then paceWrite(); flush(); lifeRequest(0); Spring.SendCommands('quitforce') else sendToHost(hh.after) end
	end
	if h and h.state ~= 'done' then
		local paused = select(3, Spring.GetGameSpeed())
		if Spring.DiffTimers(Spring.GetTimer(), h.t0) > HOLD_FAILSAFE + 15 then
			-- lifecycle backstop beyond the fail-safe below, loud (the echo is a per-leg record)
			Spring.Echo('chkora:hold-timeout ' .. h.name .. ' backstop')
			if paused then sendToHost('pause') end
			holdAfter(h)
			c2Release(h)
			h.state = 'done'
		elseif h.state == 'pausing' then
			if paused then
				if h.step and not h.stepped then
					-- B11 / C2-VIEW: a synced action armed while paused, then one single step (the 9q pattern)
					C2U.shieldArmed = false
					Spring.SendLuaRulesMsg(h.step)
					h.state = 'arming'
				elseif h.msg and not h.msgSent then
					-- rt freeze: one message to the synced half while held, no step; the capture waits for its acknowledgement
					C2U.freezeAck = false
					Spring.SendLuaRulesMsg(h.msg); h.msgSent = true
					h.state = 'msgwait'
				else
					holdingFrom(h)
				end
			end
		elseif h.state == 'msgwait' then
			if C2U.freezeAck then holdingFrom(h) end
		elseif h.state == 'arming' then
			if C2U.shieldArmed then h.frame = Spring.GetGameFrame() or 0; sendToHost('singlestep'); h.state = 'stepping' end
		elseif h.state == 'stepping' then
			if (Spring.GetGameFrame() or 0) > h.frame then h.stepped = true; holdingFrom(h) end
		elseif h.state == 'holding' then
			-- the capture marker 0.4 s into the hold (the paused frame has been drawn by then); a c2 hold's once its camera has
			-- settled (holdingFrom)
			if not h.marked and ((h.c2 and c2CameraSettled(h.name)) or (not h.c2 and Spring.DiffTimers(Spring.GetTimer(), h.t1) > 0.4)) then
				h.marked = true
				if h.c2 then pcall(function() c2Marker(h.name) end) else pcall(function() Script.LuaUI.chkora_cap(h.name) end) end
			end
			if h.marked and ackSeen(h.name) then
				-- the wrapper has captured and read the held frame (retries included): release
				-- B7 (review row 50, 30 Sep 2026): the direct getters read at the held frame for the presentation side - the
				-- unsynced dgLine with its ground normal and traces (the unsynced corner heightmap, read after the hold's paused
				-- draws), one per-leg block per hold; team 1's unit count is the term that moves. Not at 'spawned' and 'grown':
				-- they land behind the population waves' stalls (a pause sent at 131 landed on 145 and 151 - the 9q note), so
				-- the count the waves had reached by the landing frame is wall-clock (4 against 324 at 'grown' in two base runs,
				-- runs-v3/20260930-192828-check); from c2root on the holds land within a frame of their pause behind a dip at
				-- speed 0.1, and no team-1 unit is created or destroyed on gui2 between 364 and the quit.
				if h.name ~= 'spawned' and h.name ~= 'grown' then
					out(fmt('#B HELDPERLEG %s', h.name))
					out('dg ' .. dgLine(Spring.GetGameFrame() or 0, true))
					-- review row 55 (1 Oct 2026): the visible-projectiles walker at the icons hold - the three still projectiles
					-- (gui2-c2vproj) asked for allyteam 3 (the base: out of its LOS, none listed) and with -1 (all three in view)
					if h.name == 'c2icons' and C2U.vproj then
						local at3 = select(6, Spring.GetTeamInfo(3)) or -1
						local inLos, inAll = {}, {}
						for _, pid in ipairs(Spring.GetVisibleProjectiles(at3, true, true, true) or {}) do inLos[pid] = true end
						for _, pid in ipairs(Spring.GetVisibleProjectiles(-1, true, true, true) or {}) do inAll[pid] = true end
						local parts = {}
						-- (the answers alone, in spawn order: the ids are drawn from the synced random stream, ProjectileHandler.cpp:370,
						-- whose position here is keyed to the 9q hold's landing - measured: 9569/2851/11876 at a landing of 270, 8437/3059/11362 at 265)
						for _, pid in ipairs(C2U.vproj) do parts[#parts + 1] = fmt('%d,%d', inLos[pid] and 1 or 0, inAll[pid] and 1 or 0) end
						out('vproj ' .. concat(parts, ' '))
					end
					-- B7 held, third step (30 Sep 2026): the c2 wall raised at 590 (gui2-c2wall) is the terrain change between held
					-- reads (the 3100/1400 probe changes at 360, before the first): the smooth normal at its south face (the vertex
					-- row 8744 unraised, 8752 raised), a ray from the south down onto it, a level ray across it 100 above the strip
					local hw = (Spring.GetGroundHeight(2936, 8700) or 0) + 100
					out('dgw ' .. concat({ dgj(pk(Spring.GetGroundNormal(2936, 8748))),
					                       dgj(pk(Spring.TraceRayGroundInDirection(2936, hw + 200, 8600, 0, -0.70710678, 0.70710678))),
					                       dgj(pk(Spring.TraceRayGroundBetweenPositions(2936, hw, 8700, 2936, hw, 8850))) }, ' '))
					-- review row 62 (30 Sep 2026): the units selected at the held frame (the selection of 445, cleared at 500)
					out(fmt('sel %d', #(Spring.GetSelectedUnits() or {})))
					flush()
				end
				-- review row 17 (30 Sep 2026): the stock widgets loaded at this hold, from the widget (an XCall)
				if GUI2_LEG then pcall(function() Script.LuaUI.chkora_roster(h.name) end) end
				-- B28 (24 Sep 2026, gui2, the 'grown' hold): a savegame requested from THIS Update context while the frame is
				-- still held, after the capture was read (a save issued at the capture itself moved the minimap measures of
				-- the held frame's capture: pin of 22:02, 'cap|#B CAPPERLEG grown' mm/mmicon). The base stores the request
				-- (CGame::Save) and writes Saves/chkhold.ssf at the main loop's next top (SpringApp.cpp:924): gui2's
				-- footprint block ('entry Saves/chkhold.ssf') and the widget's 'holdsave' line at f=240 record it.
				if GUI2_LEG and h.name == 'grown' then Spring.SendCommands('save chkhold') end
				if h.second then
					-- 26 Sep 2026: a second capture inside the same hold, after one more single step when it names one (the 9q / 9r
					-- pattern); the crater capture that used it first is gone (30 Sep 2026)
					h.name = h.second; h.second = nil; h.step = h.secondStep; h.stepped = false; h.marked = false
					if h.secondMsg then
						-- rt freeze (the 1020 hold): the end-game box away, the paused offset 0.5, a c2 marker; released as a c2 hold
						Spring.SendCommands('endgraph 0')
						Spring.SetVideoCapturingMode(false); Spring.SetVideoCapturingTimeOffset(0.5)
						h.c2 = true; h.msg = h.secondMsg; h.secondMsg = nil; h.msgSent = false
					end
					c2Camera(h.name)   -- (the second capture's own spot; the paused draws render the new view before the 0.4 s marker)
					h.state = 'pausing'
				else
					sendToHost('pause')
					holdAfter(h)
					c2Release(h)
					h.state = 'done'
				end
			elseif h.marked and Spring.DiffTimers(Spring.GetTimer(), h.t1) > HOLD_FAILSAFE then
				Spring.Echo('chkora:hold-timeout ' .. h.name)
				sendToHost('pause')
				holdAfter(h)
				c2Release(h)
				h.state = 'done'
			end
		end
	end
end

-- 8x: the record. Message bytes as hex (a garbled delivery must not break the line), the sender's
-- player id, arrival order. The arrival FRAME is net-timed and is not recorded.
function gadget:GotChatMsg(msg, playerID)
	if type(msg) ~= 'string' or msg:sub(1, 10) ~= 'chkora:8x:' then return false end
	chatn = chatn + 1
	chatv[chatn] = fmt('chat %s %s', tostring(playerID), (msg:gsub('.', function(c) return fmt('%02x', c:byte()) end)))
	return true
end

-- 9q: the synced half's acknowledgements (SendToUnsynced 'chk9q')
-- B6 / G01 (24 Sep 2026, gui2): a group change issued from INSIDE a queued callin - every Gaia unit finished inside
-- the churn windows joins group 5 (the 4400 units of 'gui2-population2' at f=170; one GroupChanged for group 5 per
-- Update, at most the lead later, inside block 240). Units finished outside the windows are left alone: a delivery
-- pushed near a checkpoint could land on either side of it.
-- (25 Sep 2026: strip units only, x >= GUI2_STRIP_X - the unit created at E inside the hold's stepped frame is team 1
-- and finished inside the second window for most landing frames but not all; see the churn's note)
function gadget:UnitFinished(u, d, team)
	if not GUI2_LEG or team ~= 1 then return end
	local x = Spring.GetUnitPosition(u)
	if not x or x < GUI2_STRIP_X then return end
	local f = Spring.GetGameFrame() or 0
	if (f >= 121 and f <= 170) or (f >= 241 and f <= 290) then Spring.SetUnitGroup(u, 5) end
end

local function onQ9(_, what, a, b)
	if what == 'ids' then q9u.test, q9u.ref = a, b
	elseif what == 'moved' then q9u.moved = true
	elseif what == 'armed' then q9u.armed = true
	elseif what == 'armedcreate' then q9u.armedCreate = true   -- B22
	elseif what == 'armedkill' then q9u.armedKill = true end   -- B15 / N04
end

-- 9q: the readback, on the draw path after the stepped frame, gui leg only. drawPos is the unit
-- drawer's mix(preFrameTra.t, pos, timeOffset) (UnitDrawerData.cpp:372, WorldObject.h:67) and while
-- paused timeOffset is the capturing offset (Game.cpp:1341), set to 0.5 above. Second draw after the
-- step, so the drawer's Update has run on the stepped state. Expected on the base engine: reference
-- view = (C+D)/2 (moved inside the frame; the previous transform is saved at frame start,
-- Game.cpp:1752), test view = B (teleported between frames; the frame-start save already holds B).
function gadget:DrawWorld()
	if q9u.state ~= 'stepped' or HEADLESS_LEG then return end
	q9u.draws = q9u.draws + 1
	if q9u.draws < 2 then return end
	out('#B GUIPERLEG 9q')
	out(fmt('9q offset %s', g(Spring.GetFrameTimeOffset() or 0)))
	for _, e in ipairs({ { 'test', q9u.test }, { 'ref', q9u.ref } }) do
		if e[2] then
			local x, y, z = Spring.GetUnitPosition(e[2])
			local vx, vy, vz = Spring.GetUnitViewPosition(e[2], false)
			out(fmt('9q %s sim %s %s %s view %s %s %s', e[1], g(x), g(y), g(z), g(vx), g(vy), g(vz)))
		end
	end
	q9u.state = 'recorded'
end

function gadget:Initialize()
	INIT_FRAME = Spring.GetGameFrame() or -1
	-- R1-023: the second game appends to the first game's file; only a fresh first game starts it
	if not SECOND_GAME then pcall(function() os.remove(RESULTS) end) end
	gadgetHandler:AddSyncAction('chkS0',  onS0)
	gadgetHandler:AddSyncAction('chkSx',  onSx)
	gadgetHandler:AddSyncAction('chkS1',  onS1)
	gadgetHandler:AddSyncAction('chkD0',  onD0)
	gadgetHandler:AddSyncAction('chkDx',  onDx)
	gadgetHandler:AddSyncAction('chkD1',  onD1)
	gadgetHandler:AddSyncAction('chkEnd', onEnd)
	gadgetHandler:AddSyncAction('chkFtz', onFtz)   -- Unit 8 idea 4: the reverse-brake scene's record (second game)
	gadgetHandler:AddSyncAction('chkEndRead', onEndRead)   -- C1: the synced grids of the paused END frame
	gadgetHandler:AddSyncAction('chk9q',  onQ9)
	gadgetHandler:AddSyncAction('chkc2',  onC2)   -- B11 / C2-VIEW
end

function gadget:Shutdown()
	-- 8x: one aggregated per-leg block, arrival order kept (the arrival frames are net-timed)
	out('#B CHATPERLEG all')
	for i = 1, chatn do out(chatv[i]) end
	chatv, chatn = {}, 0
	-- teardown marker: with the wrapper's non-zero-exit rule (fault 1), a crash
	-- during teardown now truncates the stream instead of passing silently.
	out('#B SHUTDOWN 0')
	-- B5 / K25: the request's boundary (see lifeReq above); the tail length is deliberately absent, and so is the
	-- request's frame: the SHUTDOWN block is one of the blocks the wrapper compares ACROSS legs (c1/hc, c2/hc, hc/h1),
	-- and the quit frame differs per leg (330 / 360 / 4800 / the host's marker) - measured 24 Sep 2026, the first pin
	-- with 'req=' failed the leg agreement at this block on every pair
	for i = 1, lifeN do out(lifeLines[i]) end
	-- frameless: the frame the quit lands on is net-timed (measured 1800 on
	-- headless vs 1850 on gui). The marker's PRESENCE is the teardown-crash signal.
	-- P3-10: the per-team GetAIInfo read that stood here is GONE. It emitted
	-- 'ai <t> 0' for all 13 teams on all 4 legs, one distinct value, every run - the
	-- AIs are already deregistered by teardown, so the answer was fixed by
	-- construction. It is replaced by projectAI, sampled at checkpoints f <= 540
	-- where the value is both deterministic and variable. Removed rather than kept
	-- as a justified constant, because the readme rule is "removed, or justified" and
	-- a collector whose answer cannot change has nothing to justify.
	out('shutdown')
	flush()
	gadgetHandler:RemoveSyncAction('chkS0')
	gadgetHandler:RemoveSyncAction('chkSx')
	gadgetHandler:RemoveSyncAction('chkS1')
	gadgetHandler:RemoveSyncAction('chkD0')
	gadgetHandler:RemoveSyncAction('chkDx')
	gadgetHandler:RemoveSyncAction('chkD1')
	gadgetHandler:RemoveSyncAction('chkEnd')
	gadgetHandler:RemoveSyncAction('chkFtz')
	gadgetHandler:RemoveSyncAction('chkEndRead')
end

end
