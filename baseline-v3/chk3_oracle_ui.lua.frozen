function widget:GetInfo()
	return {
		name    = 'BAR-Checker v3 UI Oracle',
		desc    = 'Pinned LuaUI oracle: records the event stream verbatim and the LuaUI-side projection. Staged by the wrapper (hash-verified, deleted on exit).',
		author  = 'BAR-Checker',
		date    = '2026-08-27',
		license = 'GPL v2',
		layer   = -1000000,
		enabled = true,
		-- 30 Sep 2026 (review row 17): the full widget handler instead of BAR's proxy - the roster reads its widget list
		-- (barwidgets.lua NewWidget / :580-582); RegisterGlobal / DeregisterGlobal take (owner, name, ...) then
		handler = true,
	}
end

-- ============================================================================
-- L view - the third VM.  Runs INSTEAD of the stock widget set (the pinned config
-- zeroes all 303).
--
-- RULE R1: no counts, no accumulators.  EVERY delivery is written as one raw line
-- with its full argument list, in delivery order; the WRAPPER counts.  This is what
-- makes W2/W5/W19/OC-W2a/TEAMDIED/UT-C1 detectable at ARGUMENT level instead of as
-- a tally a compensating error can hide.
--
-- RULE R2 carve-out (a): CLuaUI is SetFullRead(gu->spectatingFullView) and
-- SetReadAllyTeam(gu->myAllyTeam) (LuaUI.cpp:257-259), so this stream's object
-- class is "what allyteam 0 may read".  That is the class definition, not a
-- workaround, and with globalLos off it is a live, LOS-filtered set.
--
-- RULE R2 carve-out (b): the pinned id sample records the N lowest unit ids in
-- existence REGARDLESS OF TEAM, including nil results.  Recording nil explicitly is
-- what makes a dead probe distinguishable from a live one that legitimately read
-- nothing - and it reaches enemy-side reads (read-gate-widening/A3F114) without a
-- bespoke probe list.
--
-- Appends incrementally, so /luaui reload at f=1400 cannot truncate this stream.
-- ============================================================================

local CHECK_EVERY = 60
-- R1-023 (7 Sep 2026): the in-process second game (modoption chk_second) runs 760 frames (660 until 18 Sep 2026;
-- the wrapper cuts its net record at 660, see chk3_oracle.lua)
local END_FRAME   = (tostring((Spring.GetModOptions() or {}).chk_second) == '1') and 760 or 4800
local SECOND_GAME = (tostring((Spring.GetModOptions() or {}).chk_second) == '1')   -- (26 Sep 2026) the reading AI's game, see Initialize
-- R1-009 (7 Sep 2026): a leg's scripted quit frame (c1, gui2, gui3, h8), so the backstop below must not cut it short.
-- 5 Oct 2026: the client pair's host (cfg ChkPairHost = 1; a ChkQuitFrame of 26400 until then) runs on past END until
-- its clients' exit (chk3_oracle.lua PAIR_HOST): no frame backstop (widget:GameFrame) applies to it, and its END-read
-- backstop in widget:Update counts from its marker.
local QUIT_FRAME  = Spring.GetConfigInt('ChkQuitFrame', 0) or 0
local PAIR_HOST   = (Spring.GetConfigInt('ChkPairHost', 0) or 0) == 1
local GUI2_LEG    = (Spring.GetConfigInt('ChkGui2Leg', 0) or 0) == 1   -- items 3/4 (16 Sep 2026): the second gui leg
local HEADLESS_LEG = (Spring.GetConfigInt('ChkHeadlessLeg', 0) or 0) == 1   -- B8 (24 Sep 2026): the wrapper's mark on h1/h4/h32
local PACE_LEG    = (Spring.GetConfigInt('ChkPaceLeg', 0) or 0) == 1   -- the 60% leg (30 Sep 2026; gui4's ChkRtLeg until then): this widget records nothing there
local PL_LEG      = (Spring.GetConfigInt('ChkPlLeg', 0) or 0) == 1   -- gui3 (25 Sep 2026; named 'pl' until 26 Sep 2026): the player leg
local CLIENT_LEG  = (Spring.GetConfigInt('ChkClientLeg', 0) or 0) == 1   -- D1 (25 Sep 2026): the pair client legs send nothing
if GUI2_LEG then CHECK_EVERY = 120 end   -- 24 Sep 2026: gui2's checkpoints at 120/240/360, see the note in chk3_oracle.lua
if PL_LEG then CHECK_EVERY = 120 end     -- pl (25 Sep 2026): 120-multiples, as gui2 (to 240 since 5 Oct 2026: its records end at its plq0 hold, REC_LAST)
-- B3 / K17 and B1 / K08 (24 Sep 2026, gui2 only). k17 (30 Sep 2026, review row 34 and the operator's ruling of the same
-- day: the run's sets are gone, R1): every read of the frame OUTSIDE a callin (widget:Update, DrawWorld, DrawScreen) is
-- written raw, 'k17 <kind> <frame read> <last delivered GameFrame argument>', buffered and appended to chk_k17.txt
-- with a 'window <f>' line at each gui2 checkpoint; the WRAPPER reduces each window to the set of offsets per kind and
-- digests that ('<tag>-k17.txt'). Base {0} for every kind: gs->frameNum is the last simulated frame and every GameFrame
-- of it was delivered inside its SimFrame before the Update and the draw ran. k08 (30 Sep 2026, review
-- row 31: the set of phases the run accumulated is gone, R1): ONE raw line per GameFrame delivery on gui2, written in
-- the delivery into its own per-checkpoint block '#B K08PERLEG <f>' (not the EV stream: the 9q hold lands on a
-- net-timed frame and its own events would interleave with frame-stamped lines at a landing-dependent position;
-- measured 30 Sep 2026), 'k08 <f> draw=<0|1> update=<0|1>' - whether a draw was in progress (between DrawGenesis and
-- DrawScreenPost, Game.cpp:1453/1532) and whether a Lua Update had run since the last draw ended. The base delivers
-- every GameFrame in ClientReadNet, after the previous iteration's draw and before this iteration's Update
-- (CGame::Update, then CGame::Draw -> UpdateUnsynced: eventHandler.Update, Game.cpp:1409): 'draw=0 update=0' for every
-- frame, one line per delivered frame. The gui2 window is never minimised, so no Draw skips its drawing (Game.cpp:
-- 1459-1463); a delivery inside the draw reads draw=1, one between the Update and the draw update=1.
-- B2 / K09 and B10 / C2-REQUEST (24 Sep 2026, gui2 only, f=335): the fence around a synchronous request whose service
-- raises a callin at once (Spring.SetActiveCommand -> CGuiHandler::SetActiveCommandIndex -> ActiveCommandChanged,
-- GuiHandler.cpp:1453-1461). Between 'k09 begin' and 'k09 end' the EV block holds, in order, every callin delivered
-- while the request ran: the rec()-recorded ones by their own lines, the aggregated ones (GamePaused, TeamChanged,
-- PlayerChanged, RecvLuaMsg, Console) as 'k09-in <kind>'. Base: the request's own ActiveCommandChanged deliveries and
-- nothing else; a queue drained inside a request, or a request answered before earlier notifications, changes the order.
local k09inside = false   -- k09in, its recorder, is declared after rec below
local k17buf, k17n = {}, 0     -- the raw outside-callin reads since the last window line
local k17last = nil            -- the last delivered GameFrame argument
local k08drawing, k08updSeen = false, false   -- the two raw facts the delivery line writes
local k08buf, k08n = {}, 0                    -- the delivery lines since the last checkpoint (their own block)
local function k17read(kind)
	if not (GUI2_LEG and k17last) or k17last > 360 then return end   -- (gui2's records stop at 360)
	k17n = k17n + 1; k17buf[k17n] = string.format('k17 %s %d %d', kind, Spring.GetGameFrame() or -1, k17last)   -- (string.format: fmt is declared below)
end
local function k17window(f)
	k17n = k17n + 1; k17buf[k17n] = string.format('window %d', f)
	pcall(function()
		local fh = io.open('chk_k17.txt', 'a')
		fh:write(table.concat(k17buf, '\n', 1, k17n)); fh:write('\n'); fh:close()
	end)
	k17buf, k17n = {}, 0
end
local function setkeys(s)
	local ks = {}
	for k in pairs(s) do ks[#ks + 1] = tostring(k) end
	table.sort(ks)
	return #ks > 0 and table.concat(ks, ',') or '-'
end
local ID_SAMPLE   = 24
local camJob = nil    -- 7 Sep 2026: the pending draw-path record ({ name, fn, last }), see widget:Update
-- 1 Oct 2026: the paused END read's backstop (C1 v2, chk3_oracle.lua endRead): the read is stepped, and its own 20 s
-- fail-safe kept, in the unsynced gadget's Update - a build that drops that handle's callins after the pause was sent
-- (D1-unsynced-callins-client-lost-on-a-same-frame-re-add: the pause comes from the sync action 'chkEnd', which is
-- not a callin) leaves the game paused at END until the wrapper's deadline (runs-v3/20261001-045311-quick, 603 s).
-- This widget is a separate handle: a game paused at or past END for longer than END_READ_BACKSTOP seconds gets a
-- loud line this widget records itself (AddConsoleLine -> the per-leg block) and quitforce, like the lifecycle backstop
-- in widget:GameFrame. Not a verdict: the wrapper decides; this only makes the failure fast. Never reached on a healthy
-- leg (the read ends its pause within an iteration of the drain; the gadget's fail-safe ends a stalled read at 20 s).
local END_READ_BACKSTOP = 45
local endPauseT0 = nil
-- 5 Oct 2026: the pair host runs on from END until its clients have exited (the wrapper's marker, polled every 0.5 s
-- like the gadget's wait) and only then pauses for its read; its backstop counts from the marker, paused or not (a
-- gadget whose callins stopped never sends that pause). Every other host leg: from its pause at or past END.
local pairReleased, pairPoll = not PAIR_HOST, nil
local function endReadArmed()
	if pairReleased then return true end
	local now = Spring.GetTimer()
	if not pairPoll or Spring.DiffTimers(now, pairPoll) > 0.5 then
		pairPoll = now
		pairReleased = VFS.FileExists('chk3-quit.txt', VFS.RAW)
	end
	return pairReleased
end
local RESULTS     = 'chk_results_ui.txt'

local fmt    = string.format
local sort   = table.sort
local concat = table.concat

local buf, bn = {}, 0
local ev, en  = {}, 0      -- SIM-driven deliveries, in delivery order
local nv, nn  = {}, 0      -- NET/UI-delivered, order-normalised (see below)
local pv, pn  = {}, 0      -- NOT leg-invariant on the base build; per-leg block

local function out(s) bn = bn + 1; buf[bn] = s end
-- 1 Oct 2026: on a leg with a scripted quit nothing is recorded past its quit frame - the frames after the request are
-- the engine's buffered catch-up, honoured late under a suspension (c1 ran 330 -> 360 in the variance run's third
-- check, runs-v3/20261001-065817-check: an extra checkpoint and 30 frames of deliveries). Set in widget:GameFrame.
-- 5 Oct 2026 (the operator: each leg ends on its own event): REC_LAST, the last frame a leg records when a pause can land
-- after it - the frame that requests its last hold (gui2 1020, gui3 310: plq0). A pause is a net message the server
-- broadcasts behind the frame it has reached, at or past the
-- requesting frame, so the client takes it only after that frame's simulation ends; quitPassed is set at that end
-- (widget:GameFramePost), and nothing the landing moves - the GamePaused callin, the frames before it, the release - is
-- recorded (until then gui2 recorded its 1020 pause only when it landed on 1020: variance check 9, runs-v3/20261004-
-- 093922-check, 'GamePaused 0 true' 14 -> 13 at a landing of 1023). The oracles' own loud lines stay recorded past it
-- (widget:AddConsoleLine, 'chkora:').
local REC_LAST = (GUI2_LEG and 1020) or (PL_LEG and 310) or nil
local quitPassed = false
local function rec(s) if quitPassed then return end; en = en + 1; ev[en] = s end
local function k09in(kind) if k09inside then rec('k09-in ' .. kind) end end   -- B2 / K09 (see k09inside above)

-- Two blocks, not one.  Sim-driven deliveries keep their exact order, because
-- delivery ORDER is the detector for O068 / rendering-map#2 (inline-instead-of-
-- parked delivery reorders the stream) and for W2's drain replay.
--
-- But GamePaused, RecvLuaMsg, chat and selection arrive through the NET/UI path,
-- and their position relative to sim events is wall-clock dependent: measured on
-- the BASE build, h1 and h4 disagreed at '#B EV 540' purely because GamePaused
-- landed at a different index.  Interleaving them would make leg agreement report
-- a false FAIL on every run.  They go in their own block, sorted, so a DOUBLE
-- DELIVERY is still two lines where base has one - TEAMDIED-1's detector is
-- content-and-count, not position - while their arrival index cannot break
-- leg identity.
local function recn(s) nn = nn + 1; nv[nn] = s end

-- Measured on the BASE build, these are not leg-invariant and interleaving them
-- would make leg agreement report a false FAIL on every run:
--   GamePaused              - the pause takes effect on a NET-timed frame, so at
--                             speed it can cross a checkpoint boundary (h1 had it in
--                             '#B EVNET 540', h32 did not).
--   UnsyncedHeightMapUpdate - the update RECTANGLES differ headless vs GUI
--                             (488,128..496,136 vs 488,136..496,144).
--   SelectionChanged        - fired on h1 but NOT on gui for the same scripted
--                             selection at f=240; the UI layer suppresses a
--                             redundant selection differently when rendering.
--   Console / RecvLuaMsg    - net-delivered, so which checkpoint block they land in
--                             is net-timed (h1 had the chat marker in '#B EVNET
--                             600', h32 did not).
--   PlayerChanged           - delivered on the gui leg only ('#B EVNET 1260': gui
--                             had one line, all three headless legs had none).
-- The L stream's sel / selsorted / selcount STATE fields stay leg-invariant, and
-- those are the stronger W4/W21/SEL collector anyway.
-- They keep full detection against their OWN leg's expected values - a doubled
-- GamePaused is still two lines where base has one - but cannot break cross-leg
-- identity. This bucket is closed: nothing else may be moved into it without
-- recording the coverage-reduction decision (PLAN 5).
local function recp(s) if quitPassed then return end; pn = pn + 1; pv[pn] = s end

local function flush()
	if bn == 0 then return end
	pcall(function()
		local fh = io.open(RESULTS, 'a')
		fh:write(concat(buf, '\n')); fh:write('\n'); fh:close()
	end)
	buf, bn = {}, 0
end

-- 7 Sep 2026: exact 32-bit floats as eight hex characters (see chk3_oracle.lua g()).
local PF32, sbyte = VFS.PackF32, string.byte
local function g(v) local a, b, c, d = sbyte(PF32(v or 0), 1, 4); return fmt('%02x%02x%02x%02x', a, b, c, d) end
local function nz(v) if v == nil then return 'nil' end return tostring(v) end

-- ------------------------------ event stream --------------------------------
-- Low/medium-frequency callins: one raw line per delivery, full arguments.
function widget:UnitCreated(u, d, t)         rec(fmt('UnitCreated %s %s %s', nz(u), nz(d), nz(t))) end
function widget:UnitFinished(u, d, t)        rec(fmt('UnitFinished %s %s %s', nz(u), nz(d), nz(t))) end
function widget:UnitFromFactory(u, d, t, fu, fd) rec(fmt('UnitFromFactory %s %s %s %s %s', nz(u), nz(d), nz(t), nz(fu), nz(fd))) end
-- B15 / N04 (25 Sep 2026, gui2; 30 Sep 2026, review row 68: the set of computed lags the run accumulated is gone, R1):
-- the render-destroyed notification as ONE raw line per delivery in the EV stream, 'n04 RenderUnitDestroyed <u> <d> <t>',
-- in delivery order beside the 'UnitDestroyed' lines. The base tells Lua at the unit's DELETION (CUnitHandler::
-- DeleteUnit, UnitHandler.cpp:292), one Update after a reclaimed kill (:265 QueueDeleteUnit at the kill's frame, :442
-- DeleteUnits first in the next): for the transports and their cargo of 319-358 and for the 9r unit killed in the
-- hold's third step the line follows the next frame's deletions, not its own kill. A notification at the kill sits
-- right after that unit's UnitDestroyed line instead. Both callins run inside the sim frame, so the order is the sim's.
-- Measured 25 Sep 2026: the stock renderer's re-added row draws nothing visible once the engine deleted the unit, so the
-- 'n04' capture alone could not see the build (run 20260925-194037-check against pin n04); the notification's timing
-- is what the row names first.
function widget:UnitDestroyed(u, d, t, au, ad, at)
	rec(fmt('UnitDestroyed %s %s %s %s %s %s', nz(u), nz(d), nz(t), nz(au), nz(ad), nz(at)))
end
function widget:RenderUnitDestroyed(u, d, t)
	if GUI2_LEG then rec(fmt('n04 RenderUnitDestroyed %s %s %s', nz(u), nz(d), nz(t))) end
end
function widget:UnitTaken(u, d, t, nt)       rec(fmt('UnitTaken %s %s %s %s', nz(u), nz(d), nz(t), nz(nt))) end
function widget:UnitGiven(u, d, t, ot)       rec(fmt('UnitGiven %s %s %s %s', nz(u), nz(d), nz(t), nz(ot))) end
function widget:UnitIdle(u, d, t)            rec(fmt('UnitIdle %s %s %s', nz(u), nz(d), nz(t))) end
function widget:UnitCmdDone(u, d, t, c)      rec(fmt('UnitCmdDone %s %s %s %s', nz(u), nz(d), nz(t), nz(c))) end
function widget:UnitStunned(u, d, t, s)      rec(fmt('UnitStunned %s %s %s %s', nz(u), nz(d), nz(t), nz(s))) end
function widget:UnitLoaded(u, d, t, tr)      rec(fmt('UnitLoaded %s %s %s %s', nz(u), nz(d), nz(t), nz(tr))) end
function widget:UnitUnloaded(u, d, t, tr)    rec(fmt('UnitUnloaded %s %s %s %s', nz(u), nz(d), nz(t), nz(tr))) end
function widget:UnitCloaked(u, d, t)         rec(fmt('UnitCloaked %s %s %s', nz(u), nz(d), nz(t))) end
function widget:UnitDecloaked(u, d, t)       rec(fmt('UnitDecloaked %s %s %s', nz(u), nz(d), nz(t))) end
function widget:UnitSeismicPing(x, y, z, s)  rec(fmt('UnitSeismicPing %s %s %s %s', g(x), g(y), g(z), g(s))) end
-- the LOS quartet: A3F105's signature is EXTRA lines here for dead subjects
function widget:UnitEnteredLos(u, t)         rec(fmt('UnitEnteredLos %s %s', nz(u), nz(t))) end
function widget:UnitLeftLos(u, t)            rec(fmt('UnitLeftLos %s %s', nz(u), nz(t))) end
function widget:UnitEnteredRadar(u, t)       rec(fmt('UnitEnteredRadar %s %s', nz(u), nz(t))) end
function widget:UnitLeftRadar(u, t)          rec(fmt('UnitLeftRadar %s %s', nz(u), nz(t))) end
function widget:UnitEnteredWater(u, d, t)    rec(fmt('UnitEnteredWater %s %s %s', nz(u), nz(d), nz(t))) end
function widget:UnitLeftWater(u, d, t)       rec(fmt('UnitLeftWater %s %s %s', nz(u), nz(d), nz(t))) end
function widget:UnitEnteredAir(u, d, t)      rec(fmt('UnitEnteredAir %s %s %s', nz(u), nz(d), nz(t))) end
function widget:UnitLeftAir(u, d, t)         rec(fmt('UnitLeftAir %s %s %s', nz(u), nz(d), nz(t))) end
-- widget:UnitMoveFailed REMOVED 4 Sep 2026: the engine hands UnitMoveFailed only to
-- synced handles with a watch list (LuaHandle.cpp:1965-1972), so this callin could
-- never fire; the synced half records it as 'umf' lines (row 720).
function widget:FeatureCreated(f, t)         rec(fmt('FeatureCreated %s %s', nz(f), nz(t))) end
function widget:FeatureDestroyed(f, t)       rec(fmt('FeatureDestroyed %s %s', nz(f), nz(t))) end
function widget:StockpileChanged(u, d, t, w, o, n) rec(fmt('StockpileChanged %s %s %s %s %s %s', nz(u), nz(d), nz(t), nz(w), nz(o), nz(n))) end
-- XP-2 / XP-3 (17 Sep 2026, code-review findings 1-3): the callin's arguments and, INSIDE the delivery, the same
-- getters on the subject A and on the second unit B the gadget names in chk_xpb ('xp-callin-reads'). Every value
-- is a synced field read at the delivery, so on an engine that delivers at the event it is the event-time value.
-- The reads: health, the reload frame (the healthbar widget's read, gui_healthbars_gl4.lua:706), experience,
-- height and the collision volume - the last two are the reads the reviewed port answers by a join.
-- B23 (24 Sep 2026, new 66.txt comments 5 and 7: the self-destruct icon read live after the engine flipped it,
-- GetUnitSelfDTime and GetUnitCmdDescs among the reads a port serves live inside a late delivery): two more
-- getters on the same pattern as the reads above - the self-destruct countdown (CommandAI.cpp:968-971 toggles it
-- at once on CMD.SELFD) and the checker's own command description on B (id 34567, its name and first param;
-- 'nil nil' on a unit without it), both set by 'xp-callin-reads' before each event so the two deliveries of a
-- frame read different values; a late read sees the frame's final values for both.
local function gx(v) if v == nil then return 'nil' end return g(v) end
local function xpReads(u)
	if not u then return 'nil' end
	local hp, mhp, para = Spring.GetUnitHealth(u)
	local rf = Spring.GetUnitWeaponState(u, 1, 'reloadFrame')
	local xp = Spring.GetUnitExperience(u)
	local h = Spring.GetUnitHeight(u)
	local sx, sy, sz, ox, oy, oz, vt, tt, pa = Spring.GetUnitCollisionVolumeData(u)
	local sd = Spring.GetUnitSelfDTime(u)
	local ci = Spring.FindUnitCmdDesc(u, 34567)
	local cd = ci and Spring.GetUnitCmdDescs(u, ci, ci)
	cd = cd and cd[1]
	return fmt('%s %s %s %s %s %s %s %s %s %s %s %s %s %s %s %s %s %s', gx(hp), gx(mhp), gx(para), nz(rf), gx(xp), gx(h),
	           gx(sx), gx(sy), gx(sz), gx(ox), gx(oy), gx(oz), nz(vt), nz(tt), nz(pa),
	           nz(sd), nz(cd and cd.name), nz(cd and cd.params and cd.params[1]))
end
function widget:UnitExperience(u, d, t, xp, oxp)
	local b = Spring.GetGameRulesParam('chk_xpb')
	rec(fmt('UnitExperience %s %s %s %s %s A %s B %s %s', nz(u), nz(d), nz(t), gx(xp), gx(oxp), xpReads(u), nz(b), xpReads(b)))
end
-- TEAMDIED-§1: "every pause runs its handlers twice" is two lines where base has one
function widget:GamePaused(p, paused)        k09in('GamePaused'); recp(fmt('GamePaused %s %s', nz(p), nz(paused))) end
function widget:TeamDied(t)                  rec(fmt('TeamDied %s', nz(t))) end
-- TeamChanged arrives through the NET path (a player's alliance message lands on a
-- latency-timed frame, like GamePaused), so it is recorded in the per-leg block.
function widget:TeamChanged(t)               k09in('TeamChanged'); recp(fmt('TeamChanged %s', nz(t))) end
function widget:PlayerChanged(p)             k09in('PlayerChanged'); recp(fmt('PlayerChanged %s', nz(p))) end
-- B2 / K09: the request's own notification, recorded only inside the fence (elsewhere the stock widgets' own active
-- command changes on gui2 would follow the mouse and the layout, not the schedule)
function widget:ActiveCommandChanged(id, cmdType)
	if k09inside then rec(fmt('k09-in ActiveCommandChanged %s %s', nz(id), nz(cmdType))) end
end
function widget:GameOver(winners)            rec(fmt('GameOver %s', nz(winners and #winners or 0))) end
-- UNSYNCED callin: its delivery cadence differs headless vs GUI on the base build
-- (measured: h1 vs gui diverged at '#B EV 60'), so it is order-normalised rather
-- than interleaved with sim-driven deliveries.
-- P3-RB2: REVERTED as a compared collector - it is not repeatable on the same build.
-- It was in the per-leg block because the rectangles "differ headless vs GUI" (note
-- above). That diagnosis was right and the remedy was wrong: per-leg comparison still
-- compares THIS run against a baseline taken in a DIFFERENT run, so it cannot fix
-- run-to-run instability - it only hides cross-leg instability.
--
-- MEASURED, baseline vs check, same base build, same machine:
--   h4   353 records then 360      <- the COUNT moves, not just the bounds
--   h1   360 / 360, h32 360 / 360, gui 353 / 353
--   rects differ:  443 120 535 128  vs  443 120 534 128
--   and 7 records appear in the check run that the baseline does not have
-- So all three of count, content and membership move. No projection of it is
-- repeatable, and a count-only form fails on the count.
--
-- This is the THIRD collector found in this one block by the same route, after the
-- P2-5/P2-6 key collision stopped hiding it: the collision meant the compared block
-- was the second EVPERLEG occurrence (1,734 constant PlayerChanged lines), so nothing
-- in the first one was ever really compared. SelectionChanged (P2-14) and this one
-- were both unstable the whole time.
--
-- NO COVERAGE IS LOST: nothing in coverage-classify.py or trigger-classify.py cites
-- this record. Heightmap coverage rests on the SYNCED grid in the S stream, which is
-- stable and which the oracle already prefers for exactly this reason - see the note
-- in projectPerLeg on why the unsynced heightmap is not projected at all.
-- MEASURED STABLE and still compared in the same block: Console 1/1, GamePaused 2/2,
-- RecvLuaMsg 20/20, PlayerChanged 3965/3965, on all four legs.
function widget:UnsyncedHeightMapUpdate(x1, z1, x2, z2) end
function widget:GroupChanged(gid)            recn(fmt('GroupChanged %s', nz(gid))) end
-- MEASURED NOT RUN-STABLE, and this is a FINDING, not a nuisance: on the SAME build,
-- baseline and check differed by one member (unit 5327 present in one, absent in the
-- other) on h4/h32/gui. The membership depends on which units are alive at the moment
-- the scripted selection fires, and that race is not reproducible run to run.
-- It was invisible until P2-5/P2-6: the duplicate-key collision meant the SECOND
-- EVPERLEG block - 1,734 constant PlayerChanged lines - was the one compared, so an
-- unstable collector sat behind a vacuous one.
-- Per the standard ('Repeatable ... revert nondeterministic collectors') the unstable
-- term is dropped and the stable one kept: a selection change of a given SIZE still
-- has to happen at the same checkpoint. Membership is carried by the L-stream
-- 'sel'/'selsorted' records, which are sampled at fixed frames rather than on an
-- event, and those remain compared.
-- REVERTED as a compared collector: NOT REPRODUCIBLE, measured twice on the same build.
-- First the member list differed (unit 5327 present in one capture, absent in the
-- next). Reduced to a bare count, the COUNT then differed too - 89 deliveries against
-- 88 - which is the suppression this file already documents at the top: 'fired on h1
-- but NOT on gui for the same scripted selection; the UI layer suppresses a redundant
-- selection differently'. The delivery itself is not deterministic, so no projection
-- of it can be, and the standard says revert rather than keep re-normalising.
--
-- It was invisible until P2-5/P2-6. The duplicate-key collision meant the block
-- actually compared was the SECOND EVPERLEG occurrence - 1,734 constant
-- 'PlayerChanged 0' lines - so an unstable collector sat behind a vacuous one and the
-- pair cancelled into a green.
--
-- COVERAGE IS NOT LOST: selection state is carried by the L-stream 'sel', 'selsorted',
-- 'selcount' and 'ids' records, which are sampled at FIXED FRAMES rather than on an
-- event, and those stay compared. SEL-8 / O099 / A3F017 / O096 / A3F019 / FW-W21 rest
-- on those, not on this callin.
-- N03 (30 Sep 2026, eleventh step): the read job's state, declared here because the callin below names it - declared 500
-- lines further down it bound a nil global in that function (the 'no-selection-change' of the third to tenth steps)
local n03prime, n03job = {}, nil
function widget:SelectionChanged(sel)
	if n03job and n03job.state == 'selwait' then n03job.selseen = true end   -- N03 (30 Sep 2026): the read job's wait
	if n03job then n03job.lines[#n03job.lines + 1] = fmt('n03 selchanged n=%d', #(sel or {})) end   -- fifth step: every delivery while the job runs
	-- review row 62 (30 Sep 2026): the deliveries round the c2select selection (445) and its clear (500) on gui2, into the
	-- aggregated per-leg block - their count and sizes, not their frames
	if GUI2_LEG and k17last and k17last >= 440 and k17last <= 530 then recp(fmt('SelectionChanged n=%d', #(sel or {}))) end
	-- N03, tenth step (30 Sep 2026): every delivery on the player leg, its size only (the tenth step's run wrote the frame too:
	-- the stock start selection at 30, the factory's at 45, the refresh's two at 121, the job's at 310 - a delivery's frame
	-- at speed 1 is the next Update's, not a fixed one, so the count is the record and the frame is not)
	if PL_LEG then recp(fmt('SelectionChanged n=%d', #(sel or {}))) end
end
local plAllyJoined = false   -- row 29 (2 Oct 2026): BAR's draft order has put this allyteam in game, see widget:Update
function widget:RecvLuaMsg(msg, p)
	-- Reserved prefix ONLY. Stock BAR gadgets emit their own LuaMsg traffic
	-- ("gui_chat:chataction:unsynced:add:buildicon" and friends) whose order
	-- differs between legs - recording it broke h1-vs-gui identity, which is the
	-- v2 "counting raw console lines broke leg identity" lesson in a new form.
	k09in('RecvLuaMsg')
	if msg and msg:sub(1, 7) == 'chkora:' then recp(fmt('RecvLuaMsg %s %s', nz(p), tostring(msg))) end
	-- row 29: BAR's draft order has put this allyteam in game (the gate open, see the placement in widget:Update)
	if PL_LEG and msg == 'DraftOrderAllyTeamJoined ' .. tostring(Spring.GetMyAllyTeamID()) then plAllyJoined = true end
end
function widget:AddConsoleLine(msg)
	-- Raw console traffic differs by build target (GL warnings vs headless skips)
	-- and counting it broke leg identity in v2.  Only our own reserved marker.
	k09in('Console')
	-- (5 Oct 2026: also past quitPassed - the oracles' own lines there are their fail-safes and backstops, which must stay
	-- loud; the base prints none past any leg's REC_LAST or quit frame, runs-v3/20261004-200045-baseline's consoles)
	if msg and msg:find('chkora:', 1, true) then pn = pn + 1; pv[pn] = 'Console ' .. tostring(msg) end
	-- review row 89 (1 Oct 2026): the engine's own report of the LuaGaia unsynced reload the checker sends at 1901
	-- (SyncedGameCommands.cpp:383-390) - the success line, and the failure line so a dropped reload is loud
	if msg and (msg == 'unsynced LuaGaia loaded' or msg == 'loading unsynced LuaGaia failed') then recp('Console ' .. msg) end
	-- gui2 (17 Sep 2026): the stock widget set runs on this leg; the handler's own two lines for a widget that
	-- fails to load or is removed after an error (barwidgets.lua:522-604, :845) are its record, per leg
	if GUI2_LEG and msg and (msg:find('Failed to load: ', 1, true) or msg:find('Removed widget: ', 1, true)) then recp('Console ' .. tostring(msg)) end
end

-- High-frequency callins: a single GLOBAL pinned stride, applied to a pinned list.
-- Indexed by delivery ordinal, so inserting or dropping one delivery re-indexes
-- every later sample and the whole tail of the stream changes.
local STRIDE = 64
local nDamaged, nCommand = 0, 0
function widget:UnitDamaged(u, d, t, dmg, wd, px, pa, au, ad, at)
	nDamaged = nDamaged + 1
	if nDamaged % STRIDE == 0 then
		rec(fmt('UnitDamaged/%d %s %s %s %s %s %s', STRIDE, nz(u), nz(d), nz(t), g(dmg), nz(wd), nz(au)))
	end
end
function widget:UnitCommand(u, d, t, cid, params, opts, tag)
	nCommand = nCommand + 1
	if nCommand % STRIDE == 0 then
		rec(fmt('UnitCommand/%d %s %s %s %s %s', STRIDE, nz(u), nz(d), nz(t), nz(cid), nz(tag)))
	end
end
-- gui4 (26 Sep 2026): the command the GUI issues for the emulated click (a build, id < 0) is KEPT here and swallowed (true:
-- the widget handler stops and CGuiHandler::GiveCommand returns before the selection handler, GuiHandler.cpp:978) - the
-- click's raw consequence at its own layer, with nothing net-timed behind it; 'rtorder' reads it at 840. Any other
-- command on this leg passes untouched (false). A click that reaches no CommandNotify was consumed before the GUI or
-- refused by its placement test (the echo shows the gap).
-- The placement click of the gui leg (review rows 82 and 84, 30 Sep 2026; gui4's 'rtorder' until then): armed by the job
-- at 3800 (widget:GameFrame, the B16 window), the first build command the GUI issues for it is kept here and swallowed
-- (nothing goes to the net or the sim, as on gui4) and written as '#B GUIPERLEG order' when it arrives - the GUI issues
-- it on its own draw-path pass after the emulated release, not inside the click's call (measured on gui4, 26 Sep 2026:
-- 'kept command none' right after the click, the command at the next passes). The x and z are the snapped position
-- the GUI placed (GameHelper Pos2BuildPos, unsynced); 'shift' the queue option the GUI gave it (CreateOptions,
-- GuiHandler.cpp:1633-1654: the queue key is on by InvertQueueKey = 1 on this leg).
local orderJob = { armed = false, kept = false }
function widget:CommandNotify(cmdID, params, opts)
	if orderJob.armed and not orderJob.kept and cmdID and cmdID < 0 then
		orderJob.kept = true; orderJob.armed = false
		out('#B GUIPERLEG order')
		out(fmt('order %s %s %s shift=%s', tostring(cmdID), g(params and params[1]), g(params and params[3]), tostring(opts and opts.shift)))
		return true
	end
	return false
end

-- K3 / W12: a cross-VM XCall reaching this VM. Script.LuaUI.<name> resolves a
-- GLOBAL in the LuaUI state, which a widget method is not - the first run recorded
-- XCall=0 because of exactly that. widgetHandler:RegisterGlobal exposes it.
-- Items 3/4 + the 9q view (16 Sep 2026): the capture marker. The gadget calls this while the game is held paused
-- and static; the line goes to the console, where the wrapper reads it and captures the window from outside. The
-- fields give the regions in window pixels (top-left origin) and every team's colour, all from the game's own
-- readbacks, so the measures taken from the capture rest on the game's numbers.
-- B22 (24 Sep 2026, gui2): the overhead camera over the '9r' pair (E 352/9000 created in the stepped frame, F
-- 352/9100 static), called by the gadget while the 9q hold is still on, before the second capture; the same
-- controller and height as the 9q camera of f=196
-- B15 / N04 (25 Sep 2026): 'away' puts the same camera 3000 elmos north, off the pair, between the hold's third and
-- fourth steps (the dead unit's draw flag drops and returns, see the gadget's 9q machine); the plain call brings it back
-- Review row 17 (30 Sep 2026; withdrawn 17 Sep 2026, before the variance tool): the loaded widgets' roster at each gui2
-- hold - their names, sorted, one per-leg block per hold, written when the gadget's hold machine releases the hold (an
-- XCall from chk3_oracle.lua). A widget that failed to load or was removed after an error is missing from it.
local function chkora_roster(name)
	out('#B ROSTERPERLEG ' .. tostring(name))
	local names = {}
	for _, w in ipairs(widgetHandler.widgets or {}) do
		local n = w.whInfo and w.whInfo.name
		if n then names[#names + 1] = tostring(n) end
	end
	sort(names)
	for _, n in ipairs(names) do out('roster ' .. n) end
	flush()
end
local function chkora_cam9r(away)
	Spring.SetCameraState({ mode = 1, px = 352, py = 0, pz = (away == 'away') and 6050 or 9050, height = 400, angle = 0.25, flipped = -1 }, 0)
end
-- B11 / C2-VIEW (25 Sep 2026): the c2 captures' camera - the FPS controller with an absolute position and rotation
-- (Camera.cpp:520-527: forward.y = cos(rx), forward.z = -sin(rx) cos(ry)): hgt above the content's ground and hgt
-- south of the content, pitched 45 degrees (rx 3pi/4, ry 0); above 1000 straight down over the content (rx pi)
-- Review row 61 (30 Sep 2026): the plate hold's ground - the map's 1024-elmo texture square under the content shows a
-- flat (0, 0, 0.5) while the hold is up (Spring.SetMapSquareTexture; the 4 x 4 Lua texture is filled in DrawScreen, the
-- first draw after the camera call - gl.RenderToTexture needs a draw callin), and the camera looks straight down on it
-- from 400, so the stock AO plate's darkening of the flat colour is a blob of the wrapper's 'plate' class round the
-- model. The set and the restore echo 'chkora:c2tex ...' (a per-leg console record).
local c2tex = { want = false, set = false, id = nil, sx = 0, sy = 0 }
local function chkora_c2tex(on)
	if on then c2tex.want = true; return end
	if c2tex.set then
		local ok = Spring.SetMapSquareTexture(c2tex.sx, c2tex.sy, '')
		Spring.Echo('chkora:c2tex off ' .. tostring(ok))
	end
	c2tex.want, c2tex.set = false, false
end
local function c2texDraw()
	if not c2tex.want or c2tex.set then return end
	if not c2tex.id then
		c2tex.id = gl.CreateTexture(4, 4, { fbo = true, min_filter = GL.NEAREST, mag_filter = GL.NEAREST, wrap_s = GL.REPEAT, wrap_t = GL.REPEAT })
	end
	if not c2tex.id then Spring.Echo('chkora:c2tex no texture'); c2tex.want = false; return end
	gl.RenderToTexture(c2tex.id, function() gl.Clear(GL.COLOR_BUFFER_BIT, 0, 0, 0.5, 1) end)
	local ok = Spring.SetMapSquareTexture(c2tex.sx, c2tex.sy, c2tex.id)
	Spring.Echo(fmt('chkora:c2tex %d,%d %s', c2tex.sx, c2tex.sy, tostring(ok)))
	c2tex.set = true
end
-- 5 Oct 2026 (the operator): a c2 hold's marker turns its world anchors into screen pixels (chkora_cap), so it waits for
-- its own camera to be applied - the camJob rule of the box, pick and order jobs (widget:Update: two Updates in a row
-- read the same applied camera), never a timer or a frame count after the set. The gadget sets the hold's camera again
-- once the frame is held ('settle') and writes the marker when chkora_c2settled() names that hold (chk3_oracle.lua
-- holdingFrom). Until then the marker went out 0.4 s into the hold with whatever camera was applied: in sweep 6
-- (B1-luaui-gameframe-delivered-inside-the-draw) c2selfd's anchors came out at y 1208 - the c2icons hold's view.
local c2settled = nil
local function chkora_c2settled() return c2settled end
local function chkora_camc2(px, cz, hgt, name, settle)
	hgt = hgt or 400
	local gh = Spring.GetGroundHeight(px, cz) or 0
	if name == 'c2plate' then
		-- straight down over the content from 400 (review row 61); the flat ground square under it
		c2tex.sx, c2tex.sy = math.floor(px / 1024), math.floor(cz / 1024)
		chkora_c2tex(true)
		Spring.SetCameraState({ mode = 0, px = px, py = gh + hgt, pz = cz, dx = 0, dy = -1, dz = 0, rx = math.pi, ry = 0, rz = 0 }, 0)
	elseif hgt > 1000 then
		-- 1200 elmos south of the content: its icon draws ~72 px above the view's centre, clear of the stock pause text
		Spring.SetCameraState({ mode = 0, px = px, py = gh + hgt, pz = cz + 1200, dx = 0, dy = -1, dz = 0, rx = math.pi, ry = 0, rz = 0 }, 0)
	else
		Spring.SetCameraState({ mode = 0, px = px, py = gh + hgt, pz = cz + hgt, dx = 0, dy = -0.70710678, dz = -0.70710678, rx = 0.75 * math.pi, ry = 0, rz = 0 }, 0)
	end
	if settle then
		if camJob and camJob.name:sub(1, 3) ~= 'c2:' then Spring.Echo('chkora:camjob-collision ' .. tostring(name) .. ' over ' .. tostring(camJob.name)) end
		c2settled = nil
		camJob = { name = 'c2:' .. tostring(name), fn = function() c2settled = name end }
	end
end
-- (25 Sep 2026: 'yoffs', a table of world-height offsets per anchor letter, for an anchor off the ground - the self-D
-- holds' B below the model)
local function chkora_cap(name, ax, az, bx, bz, cx, cz, dx, dz, extra, yoffs, more)
	local vsx, vsy = Spring.GetViewGeometry()
	vsx = vsx or 0; vsy = vsy or 0
	local anchors = nil
	if ax then
		-- the 9q anchors: the test unit's A, its AB midpoint and B; the reference unit's C, CD midpoint and D,
		-- projected by the game to window pixels (top-left origin) at this capture's camera
		local pts = { { 'A', ax, az }, { 'M', (ax + bx) / 2, az }, { 'B', bx, bz } }
		if cx then pts[#pts + 1] = { 'C', cx, cz }; pts[#pts + 1] = { 'N', (cx + dx) / 2, cz }; pts[#pts + 1] = { 'D', dx, dz } end
		if type(more) == 'table' then for _, m in ipairs(more) do pts[#pts + 1] = { m[1], m[2], m[3] } end end   -- (26 Sep 2026: extra labelled points, the 9r wreck's G)
		local a = {}
		for _, p in ipairs(pts) do
			local y = (Spring.GetGroundHeight(p[2], p[3]) or 0) + ((type(yoffs) == 'table' and yoffs[p[1]]) or 0)
			local sx, sy = Spring.WorldToScreenCoords(p[2], y, p[3])
			a[#a + 1] = fmt('%s:%d,%d', p[1], math.floor((sx or 0) + 0.5), math.floor(vsy - (sy or 0) + 0.5))
		end
		anchors = table.concat(a, ';')
	end
	local mx, my, mw, mh = Spring.GetMiniMapGeometry()
	local parts = { 'chkcap:' .. tostring(name), fmt('view=%dx%d', vsx, vsy) }
	-- B22 (24 Sep 2026): the '9r' marker carries no minimap field, so the wrapper takes no minimap measure of that
	-- capture: the unit created moments before it puts a fresh dot on BAR's minimap (the PIP widget, redrawn on its own
	-- clock) - measured racing the 9q capture's mm/mmblob/mmicon when the creation rode the 9q step. The 9r record is
	-- the view (the two clusters against the anchors).
	-- 25 Sep 2026: the 9q marker carries no minimap field either - the gui2 churn ticks inside the hold's landing window
	-- (241-290: a 24-unit slice of the strip selected every six frames) and the PIP widget marks selected units on a
	-- texture redrawn on its own clock, so which tick's selection the capture shows is wall-clock (measured on pin b18e,
	-- both runs landing at 272: 'mm 1 11' against 24 on the strip's block). The 9q record is the view; the minimap dot
	-- records are the 'spawned' and 'grown' captures' (dotteams=2).
	-- (25 Sep 2026: the c2 captures carry none either - the same churn-and-PIP argument, and units of teams 3 and 4)
	-- 26 Sep 2026: the player leg's captures (plq at 66, plq5, plghost, plghost2, plq0) carry no minimap field either - the same
	-- PIP-widget cadence: pin b3's third plain check read 'mm 0 7' / 'dots 0 6' at plq against the baseline's 0 / 0 (the factory
	-- and its units created moments before the hold); their records are the menu's count and colour, never the minimap
	-- 27 Sep 2026: '9q' carries the minimap field again - it lost it on 25 Sep for team 1's chance lines (the removals at 190-229 under
	-- BAR's minimap widget refreshing on its own clock), which also dropped team 2's 'dots 2' at the 8000-unit hold, the engine-drawn
	-- path of item 3 (row 336; the build mm3-minimap-icon-size-cached-for-odd-units was measured on it on 17 Sep). The wrapper
	-- measures the dot team(s) only for this capture (Measure-Capture: dotteams=).
	if name ~= '9r' and name ~= 'n04' and name:sub(1, 2) ~= 'c2' and not PL_LEG then parts[#parts + 1] = fmt('minimap=%d,%d,%d,%d', mx or 0, vsy - (my or 0) - (mh or 0), mw or 0, mh or 0) end
	-- 26 Sep 2026: the player-list rectangle and the roster names travel only with the gui2 captures that carried them
	-- before 25 Sep 2026 (spawned, grown, 9q, 9r, n04, endgraph). MEASURED: the OCR read of the first AI name is on
	-- the OCR's own boundary on the C2-VIEW holds' backdrop - the same panel read 'missing' on 3 of 66 c2root photographs
	-- (pixels within 3 units of a passing one) and on none of 2067 reads of the older captures; the paused sequence
	-- of 26 Sep 2026 stopped on it. The roster is the older captures' record; the C2-VIEW and gui3 captures carry
	-- their own component records only.
	local roster = (not PL_LEG) and name:sub(1, 2) ~= 'c2'
	local api = roster and WG['advplayerlist_api'] or nil
	if api and api.GetPosition then
		local p = api.GetPosition()
		if type(p) == 'table' and p[4] then
			-- {top, left, bottom, right} in GL coordinates -> x, y, w, h with a top-left origin
			parts[#parts + 1] = fmt('playerlist=%d,%d,%d,%d', math.floor(p[2]), math.floor(vsy - p[1]), math.floor(p[4] - p[2]), math.floor(p[1] - p[3]))
		end
	end
	-- only teams with a player or an AI: a leaderless team is 'takeable' to the game's minimap widget
	-- (gui_pip.lua:10634-10641) and it blinks that team's icons on the wall clock, so their pixels cannot be a record
	local cols = {}
	for _, t in ipairs(Spring.GetTeamList() or {}) do
		local _, leader, _, hasAI = Spring.GetTeamInfo(t, false)
		local leaderSpec = true
		if leader and leader >= 0 then local _, _, spec = Spring.GetPlayerInfo(leader, false); leaderSpec = spec end
		if hasAI or (leader and leader >= 0 and not leaderSpec) then   -- a team led by a spectator (the script's teams 0, 3-11) holds no content
			local r, g, b = Spring.GetTeamColor(t)
			cols[#cols + 1] = fmt('%d:%d,%d,%d', t, math.floor((r or 0) * 255 + 0.5), math.floor((g or 0) * 255 + 0.5), math.floor((b or 0) * 255 + 0.5))
		end
	end
	parts[#parts + 1] = 'teams=' .. table.concat(cols, ';')
	-- the team whose dots are the minimap size record (set by the gadget's gui2-colour phase); team 1 holds the
	-- commander and the 9q pair, whose two dots sit two minimap pixels apart and merge or split with the render
	local dotTeam = Spring.GetGameRulesParam('chk_dotteam')
	if dotTeam then parts[#parts + 1] = 'dotteams=' .. tostring(dotTeam) end
	-- the roster the player list must show: every player's name and every AI team's name (BAR's ai_namer writes
	-- it to the rules param 'ainame_<team>'; the fixed GameID of the gui2 script makes it the same every run)
	local names = {}
	-- spectators are not part of it: the list does not show a spectator's name in its rows (measured 16-17 Sep 2026:
	-- 'name ChkRunner missing' at every hold on the stock engine), and a name that can never be found would only
	-- drive the wrapper's re-capture fail-safe on every hold
	for _, p in ipairs(Spring.GetPlayerList() or {}) do
		local nm, _, spec = Spring.GetPlayerInfo(p, false)
		if nm and nm ~= '' and not spec then names[#names + 1] = (nm:gsub('[^%w_]', '')) end
	end
	for _, t in ipairs(Spring.GetTeamList() or {}) do
		local _, _, _, isAI = Spring.GetTeamInfo(t, false)
		if isAI then
			local nm = Spring.GetGameRulesParam('ainame_' .. t)
			if nm and nm ~= '' then names[#names + 1] = (tostring(nm):gsub('[^%w_]', '')) end
		end
	end
	if roster then parts[#parts + 1] = 'names=' .. table.concat(names, ';') end
	if anchors then parts[#parts + 1] = 'anchors=' .. anchors end
	if extra then parts[#parts + 1] = extra end   -- B13 (25 Sep 2026): the player leg's 'menu=x,y,w,h' cell rectangle
	-- gui2 (17 Sep 2026): a roster of the handler's loaded widgets at each hold was tried here and WITHDRAWN the same
	-- day. Stock widgets that remove themselves do so silently, and several do it in widget:PlayerChanged, a net-
	-- delivered event whose arrival relative to a paused hold depends on the machine's load: in the regression sweep
	-- the roster moved in 18 check-mode cases whose faults lay elsewhere (kinds 'widget' alone). The handler's own
	-- console lines (AddConsoleLine) stayed identical in every one of those runs and remain the record.
	Spring.Echo(table.concat(parts, ' '))
end

local function chkora_xcall(...)
	recn(fmt('XCall %d', select('#', ...)))
	return 1
end

-- ------------------------------ L projection --------------------------------
local function project(f)
	out(fmt('#B L %d', f))
	local us = Spring.GetAllUnits()
	sort(us)
	for _, u in ipairs(us) do
		local x, y, z = Spring.GetUnitPosition(u)
		local hp, _, para = Spring.GetUnitHealth(u)
		out(fmt('u %d %s %s %s %s %s %s %s %s',
			u, nz(Spring.GetUnitDefID(u)), nz(Spring.GetUnitTeam(u)),
			g(x), g(y), g(z), g(hp), g(para), nz(Spring.IsUnitSelected(u))))
	end

	-- W4 / W21 / W23: the exact dead-ID readers the findings name, called against a
	-- selection the timeline guarantees holds dead ids.
	local sel = Spring.GetSelectedUnits() or {}
	sort(sel)
	out(fmt('sel %s', concat(sel, ',')))
	local sorted = Spring.GetSelectedUnitsSorted() or {}
	local keys = {}
	for k in pairs(sorted) do if type(k) == 'number' then keys[#keys + 1] = k end end
	sort(keys)
	local parts = {}
	for _, k in ipairs(keys) do parts[#parts + 1] = fmt('%d:%d', k, #(sorted[k] or {})) end
	out(fmt('selsorted %s', concat(parts, ',')))
	out(fmt('selcount %s', nz(Spring.GetSelectedUnitsCount())))
	for _, gid in ipairs(Spring.GetGroupList and (function()
			local t = {}
			for k in pairs(Spring.GetGroupList() or {}) do t[#t + 1] = k end
			sort(t); return t
		end)() or {}) do
		local gu = Spring.GetGroupUnits(gid) or {}
		sort(gu)
		out(fmt('grp %d %s', gid, concat(gu, ',')))
	end

	-- pinned id sample (R2 carve-out b): lowest N ids regardless of team, nil kept.
	local all = Spring.GetAllUnits() or {}
	local ids = {}
	for _, u in ipairs(all) do ids[#ids + 1] = u end
	sort(ids)
	for i = 1, math.min(ID_SAMPLE, #ids) do
		local u = ids[i]
		local cmd = Spring.GetUnitCurrentCommand and Spring.GetUnitCurrentCommand(u)
		out(fmt('ids %d %s %s %s', u, nz(Spring.GetUnitTeam(u)), nz(Spring.GetUnitDefID(u)), nz(cmd)))
	end
	out(fmt('gs %s %s', nz(Spring.GetGameFrame()), nz(select(3, Spring.GetGameSpeed()))))
end

-- LD: the deep classes through the LuaUI VM. E/S hold the REAL command queue; U
-- and L hold the boundary snapshot, and an in-place param edit invisible to the
-- snapshot is exactly that divergence (CmdQueueSnapshotStale / A3F089).
local function projectDeep(f)
	out(fmt('#B LD %d', f))
	local us = Spring.GetAllUnits()
	sort(us)
	for _, u in ipairs(us) do
		local cmds = Spring.GetUnitCommands(u, 4)
		if type(cmds) == 'table' then
			for ci, c in ipairs(cmds) do
				local ps = {}
				for _, v in ipairs(c.params or {}) do ps[#ps + 1] = g(v) end
				out(fmt('cmd %d %d %s %s %s', u, ci, nz(c.id), nz(c.tag), concat(ps, ',')))
			end
		end
		local pl = Spring.GetUnitPieceList(u)
		if type(pl) == 'table' then
			for pi = 1, math.min(#pl, 6) do
				local x, y, z = Spring.GetUnitPiecePosDir(u, pi)
				out(fmt('pc %d %d %s %s %s', u, pi, g(x), g(y), g(z)))
			end
		end
	end
end

-- GUIDRAW: per-leg GUI stream. Draw-STATE (queryable), not framebuffer content -
-- PLAN 3.3 predicts pixel data fails its stability gate, and these are the half
-- likely to survive. Carries W17 (zombie ground plates) and the DrawGuardZero-
-- Substitution half of wrong-visuals. Sampled from GameFrame, never a draw callin.
local function projectDraw(f)
	out(fmt('#B GUIPERLEG %d', f))
	-- Decal registry records REMOVED 4 Sep 2026 (census housekeeping): with track
	-- decals excluded (their id<->frame pairing is draw-timed) the gui baseline held
	-- ZERO non-track decals - BAR does not put its building plates into the engine's
	-- ground-decal registry (GetAllGroundDecals), so the surface was empty by
	-- construction. The queued ground-plate idea must choose a surface BAR populates.
	-- GetUnitDrawFlag and GetVisibleUnits are DROPPED, on measurement, not on
	-- principle. PLAN 3.3 gated the draw-side collectors on liveness AND mutation
	-- AND stability; draw flags failed stability - two consecutive gui runs of the
	-- same base build gave 'df 3807 0' and 'df 3807 128', because the flag records
	-- what the renderer decided that frame. So O064 / DrawGuardZeroSubstitution is
	-- UNCOVERED on measured grounds, which is the outcome PLAN 3.3 predicted.
	-- Decal identity/creation-frame above is synced-frame derived and is kept
	-- provisionally, subject to the same stability gate.
	-- R1-073 (6 Sep 2026; 7 Sep 2026 reduced to the controller state): camera readback -
	-- controller mode and name. Spring.SetCameraState writes the controller's state
	-- synchronously, so this is the state the sim frame left, on every leg (headless legs
	-- carry a camera too). The APPLIED position and direction are not read here any more:
	-- they are set on the draw path (CGame::UpdateUnsynced, Game.cpp:1211, from CGame::Draw)
	-- and a GameFrame read of them depended on a draw having happened since the last
	-- scripted change (measured 7 Sep 2026 under a loaded sweep: none had); they are recorded
	-- where the draw path is guaranteed, in the '#B GUIPERLEG box' and 'pick' blocks below.
	-- The scripted mode changes in widget:GameFrame make it a live, varying record;
	-- per-leg compared (GUIPERLEG) against the baseline, exempt from leg agreement.
	local cs = Spring.GetCameraState()
	out(fmt('cam %s %s', tostring(cs and cs.mode), tostring(cs and cs.name)))
	-- R1-055 (6 Sep 2026): unsynced path requests for two fixed endpoints with the
	-- bot move class (UnitDefNames.armpw.moveDef.id is the pathType number
	-- Spring.RequestPath accepts), node count and last node recorded, the path
	-- objects dropped and a collection forced so the finalizer that deletes the
	-- path runs inside the run. No gadget or stock widget calls RequestPath
	-- (measured: grep of BAR.sdd luarules and luaui, one hit in a profiler label).
	-- Endpoints lie inside the two side zones where the bots spawn and walk (land,
	-- hm samples +46..+73): a first pair through the terraform area returned no path
	-- at all (that area is under -83 elmos of water for a bot; measured 'path 1 nil').
	-- LATE WINDOW ONLY (f >= 4560, after the last scripted phase): an unsynced
	-- request is not free of synced consequences in this engine - QTPFS registers
	-- unsynced searches in the same registry as synced ones (rts/Sim/Path/QTPFS/
	-- PathManager.cpp:146-227, UnsyncedPathSearch) - and MEASURED, requests at every
	-- checkpoint moved the synced game from S 420 on (50 bot lines in the requested
	-- corridor, x 7400-8000 z 1780-1950, off by micro-amounts against the baseline made
	-- without them: runs-v3/20260906-013931-baseline vs 20260906-045239-baseline),
	-- which changed the collateral kinds of eleven older broken builds in the sweep.
	-- By f=4560 both player teams are dead and no unit is pathing, so the requests
	-- perturb nothing that any record or build depends on.
	local pt = f >= 4560 and UnitDefNames and UnitDefNames.armpw and UnitDefNames.armpw.moveDef and UnitDefNames.armpw.moveDef.id
	if pt then
		for pi, ep in ipairs({ { 7050, 1050, 8350, 1750 }, { 7000, 3050, 8400, 3750 } }) do
			local path = Spring.RequestPath(pt, ep[1], 0, ep[2], ep[3], 0, ep[4], 8)
			if path then
				local nodes = path:GetPathWayPoints() or {}
				local last = nodes[#nodes]
				out(fmt('path %d %d %s %s %s', pi, #nodes,
					last and g(last[1]) or 'nil', last and g(last[2]) or 'nil', last and g(last[3]) or 'nil'))
			else
				out(fmt('path %d nil', pi))
			end
		end
		collectgarbage('collect')
	end
	-- R1-034 (7 Sep 2026): the engine's ground-decal registry, TRACK decals only, as
	-- id-free lines sorted within the checkpoint. Ids are slots handed out in the
	-- iteration order of a map keyed by unit pointer and were measured to permute
	-- between two runs of one build while the tracks did not (idea record), so they
	-- are dropped. Fields are the raw getters: creation frame min/max
	-- (GetGroundDecalCreationFrame), the four quad corners (GetGroundDecalQuadPos),
	-- alpha and falloff (GetGroundDecalAlpha) and the owner's unit def
	-- (GetGroundDecalOwner -> GetUnitDefID, -1 when the owner is gone). Headless legs
	-- have GroundDecals off (IGroundDecalDrawer.cpp:15 headlessValue(false)), so their
	-- list is empty by construction and the gui leg is the live companion; the wrapper's
	-- census counts the lines. Track creation, placement and lifetime are functions of
	-- synced state on the base engine (GroundDecalHandler.cpp:1250 AddTrack: the
	-- unit-moved event, gs->frameNum, newPos + frontdir * trackDecalOffset, def
	-- constants), gated by the local player's line of sight (:1259) - synced too.
	local trk = {}
	for _, did in ipairs(Spring.GetAllGroundDecals and Spring.GetAllGroundDecals() or {}) do
		if Spring.GetGroundDecalType(did) == 'track' then
			local f0, f1 = Spring.GetGroundDecalCreationFrame(did)
			local x1, z1, x2, z2, x3, z3, x4, z4 = Spring.GetGroundDecalQuadPos(did)
			local a, af = Spring.GetGroundDecalAlpha(did)
			local owner = Spring.GetGroundDecalOwner(did)
			local odef = (owner and Spring.GetUnitDefID(owner)) or -1
			trk[#trk + 1] = fmt('trk %s %s %s %s %s %s %s %s %s %s %s %s %d', nz(f0), nz(f1),
				g(x1), g(z1), g(x2), g(z2), g(x3), g(z3), g(x4), g(z4), g(a), g(af), odef)
		end
	end
	sort(trk)
	for i = 1, #trk do out(trk[i]) end
	-- R1-015: the pick grid is taken on the draw path, once, in '#B GUIPERLEG pick' (runPick below).
end

-- EXPERIMENT: enable the engine profiler from a GAME FRAME, not Initialize.
-- The first attempt issued 'debug 1' in widget:Initialize, which runs DURING LOAD, and the
-- gui leg then hung before frame 0 and was killed at the 600s timeout. Hypothesis: that was
-- a load-time ordering problem, not the inherent cost of debug rendering.
-- ----------------------- draw-path camera records (7 Sep 2026) -----------------------
-- A camera set from Lua only changes the controller's state. The camera that
-- Spring.TraceScreenRay and the engine's mouse box use is updated in CGame::UpdateUnsynced
-- (Game.cpp:1211, called from CGame::Draw, :1436) through CameraHandler::UpdateController /
-- UpdateTransition, i.e. on the draw path, and widget:Update runs later in that same
-- UpdateUnsynced (eventHandler.Update, Game.cpp:1409). A GameFrame read of the applied
-- camera therefore depended on a draw having happened since the set - wall-clock cadence,
-- and measured 7 Sep 2026: under a loaded sweep the f=990 box ran on the previous camera.
-- Every applied-camera record now runs from widget:Update, on the second Update at which
-- the applied position and direction equal the previous Update's (a zero-time transition is
-- applied whole by the first UpdateTransition; the second Update proves it settled), over
-- content that is identical at every sim frame the Update can land on: stationary, isolated
-- Gaia units, terrain and map features. So the record depends on the draw path having run,
-- never on WHEN it ran. It runs on every leg: UpdateUnsynced runs on the headless legs too
-- (their checkpoint 'cam' lines followed every scheduled mode change). If the draw path never
-- runs before END the block is missing and the run fails loudly.
local BOX_CAM  = { mode = 1, px = 3072, py = 0, pz = 10900, height = 400, angle = 0.25, flipped = -1 }
local PICK_CAM = { mode = 1, px = 0.5 * Game.mapSizeX / 16, py = 0, pz = 13.5 * Game.mapSizeZ / 16,
                   height = 400, angle = 0.25, flipped = -1 }

local function camLine()
	local cx, cy, cz = Spring.GetCameraPosition()
	local dx, dy, dz = Spring.GetCameraDirection()
	local cs = Spring.GetCameraState()
	out(fmt('cam %s %s %s %s %s %s %s %s', tostring(cs and cs.mode), tostring(cs and cs.name),
		g(cx), g(cy), g(cz), g(dx), g(dy), g(dz)))
end

-- N2-016: a drag-box selection through the real mouse path over the Gaia group of
-- chk3_oracle.lua 'box-gaia-group' (six solars around 3072, 10900). LuaUI's
-- debug.emulateMouseMove / Press / Release (rts/Lua/LuaDebugExtra.cpp) call
-- CMouseHandler::MouseMove / MousePress / MouseRelease, and a release with a drag longer
-- than MouseDragSelectionThreshold runs the engine's box selection. The headless legs have
-- an 8 x 8 view, so their boxes select nothing by construction ('none'); the gui leg is the
-- live one. Two drags from the view centre towards the upper-left and the lower-left corner,
-- each with its ground rectangle and the raw units inside it as companions.
-- 1-2 Oct 2026 (N05, the operator's rulings 38 and 50): the drag-select build's scene is a second box over the same pocket
-- at the END hold (runBoxLate below): six Gaia dragon's teeth created at 4797 ('box-gaia-late'), two of them - one per drag -
-- deleted at 4799; the drags list the survivors, and a box selection that still answers a retired unit (the build
-- N05-drag-select-answers-retired-id) lists the dead ones too - the raw companions never do.
local function runBox()
	out('#B GUIPERLEG box')
	camLine()
	local vsx, vsy = Spring.GetViewGeometry()
	if not (vsx and vsx > 0 and debug and debug.emulateMouseMove) then out('box unavailable'); return end
	local prev = Spring.GetSelectedUnits() or {}
	local function drag(yFrac)
		local px1, py1 = math.floor(vsx * 0.55), math.floor(vsy * 0.55)
		local px2, py2 = math.floor(vsx * 0.05), math.floor(vsy * yFrac)
		local _, g1 = Spring.TraceScreenRay(px1, py1, true)
		local _, g2 = Spring.TraceScreenRay(px2, py2, true)
		local rect, inside = 'nil', 'none'
		if type(g1) == 'table' and type(g2) == 'table' then
			rect = fmt('%s %s %s %s', g(g1[1]), g(g1[3]), g(g2[1]), g(g2[3]))
			local ids = Spring.GetUnitsInRectangle(math.min(g1[1], g2[1]), math.min(g1[3], g2[3]),
				math.max(g1[1], g2[1]), math.max(g1[3], g2[3])) or {}
			sort(ids)
			if #ids > 0 then inside = concat(ids, ',') end
		end
		debug.emulateMouseMove(px1, py1)
		debug.emulateMousePress(1)
		debug.emulateMouseMove(px2, py2)
		debug.emulateMouseRelease(1)
		local got = Spring.GetSelectedUnits() or {}
		sort(got)
		return rect, inside, (#got > 0 and concat(got, ',') or 'none')
	end
	local rectA, unitsA, selA = drag(0.10)
	out(fmt('boxArect %s', rectA))
	out(fmt('boxAunits %s', unitsA))
	out(fmt('boxA %s', selA))
	local rectB, unitsB, selB = drag(0.90)
	out(fmt('boxBrect %s', rectB))
	out(fmt('boxBunits %s', unitsB))
	out(fmt('boxB %s', selB))
	debug.emulateMouseMove(math.floor(vsx / 2), math.floor(vsy / 2))
	Spring.SelectUnitArray(prev)
end

-- N05 drag-select (2 Oct 2026): runBox over the late teeth, at the END hold (the camera set at 4790, the job at 4799;
-- the hold's Updates run it once the camera has settled). Its own block and labels: boxC / boxD. The end-game box,
-- up since the game over at S 1500, takes every press inside x 0.14-0.86, y 0.1-0.8 of the view (CEndGameBox::MousePress,
-- EndGameBox.cpp:97-109; the 'order' job of 3800 meets the same): put away for the drags ('endgraph 0', enabledMode 0
-- takes none, :100) and shown again at once. MEASURED 2 Oct 2026 (run 20261002-011438, gui): with the box up the
-- first drag selected nothing (boxC 'none', three units inside the same rectangle the box of 1021 selects from) and
-- the second selected its three - the first press was the box's.
local function runBoxLate()
	out('#B GUIPERLEG boxlate')
	camLine()
	local vsx, vsy = Spring.GetViewGeometry()
	if not (vsx and vsx > 0 and debug and debug.emulateMouseMove) then out('boxlate unavailable'); return end
	local prev = Spring.GetSelectedUnits() or {}
	local function drag(yFrac)
		local px1, py1 = math.floor(vsx * 0.55), math.floor(vsy * 0.55)
		local px2, py2 = math.floor(vsx * 0.05), math.floor(vsy * yFrac)
		local _, g1 = Spring.TraceScreenRay(px1, py1, true)
		local _, g2 = Spring.TraceScreenRay(px2, py2, true)
		local rect, inside = 'nil', 'none'
		if type(g1) == 'table' and type(g2) == 'table' then
			rect = fmt('%s %s %s %s', g(g1[1]), g(g1[3]), g(g2[1]), g(g2[3]))
			local ids = Spring.GetUnitsInRectangle(math.min(g1[1], g2[1]), math.min(g1[3], g2[3]),
				math.max(g1[1], g2[1]), math.max(g1[3], g2[3])) or {}
			sort(ids)
			if #ids > 0 then inside = concat(ids, ',') end
		end
		debug.emulateMouseMove(px1, py1)
		debug.emulateMousePress(1)
		debug.emulateMouseMove(px2, py2)
		debug.emulateMouseRelease(1)
		local got = Spring.GetSelectedUnits() or {}
		sort(got)
		return rect, inside, (#got > 0 and concat(got, ',') or 'none')
	end
	Spring.SendCommands('endgraph 0')   -- the end-game box put away for the drags (see above)
	local rectC, unitsC, selC = drag(0.10)
	out(fmt('boxCrect %s', rectC))
	out(fmt('boxCunits %s', unitsC))
	out(fmt('boxC %s', selC))
	local rectD, unitsD, selD = drag(0.90)
	out(fmt('boxDrect %s', rectD))
	out(fmt('boxDunits %s', unitsD))
	out(fmt('boxD %s', selD))
	Spring.SendCommands('endgraph 1')
	debug.emulateMouseMove(math.floor(vsx / 2), math.floor(vsy / 2))
	Spring.SelectUnitArray(prev)
end

-- R1-015: the real cursor pick route (Spring.TraceScreenRay -> TraceRay::GuiTraceRay,
-- TraceRay.cpp:371, the same function a click uses) for a fixed 5 x 5 grid of view pixels
-- under PICK_CAM: the hit kind with the unit or feature id, or the ground point. Per leg
-- (the headless legs' 8 x 8 view, the gui leg's 800 x 600).
-- B14 / N03 (25 Sep 2026): the default command for a selected cloakable builder over an enemy, read on the gui leg's
-- draw path once the camera settled (the camJob pattern of the box, pick and shift records), once per STATIC cloak
-- state: 'plain' (never wants cloak), 'cloaked' (wants cloak from 80) and 'decloaked' (wanted cloak from 80, not from
-- 100) - the three commanders the gadget holds from 20 to 590. The read: the unit selected, the cursor on the enemy
-- solar (debug.emulateMouseMove: a MouseMove through the normal pipeline, bottom-left y like WorldToScreenCoords gives,
-- LuaDebugExtra.cpp:179-193 / Camera.cpp:581-593 - the three earlier forms passed vsy - sy and mirrored the cursor
-- onto the ground: measured, Move in every read while TraceScreenRay at the unmirrored point hit the solar), then
-- Spring.GetDefaultCommand -> CGuiHandler::GetDefaultCommand (GuiHandler.cpp:1682) -> CSelectedUnitsHandler::
-- GetDefaultCmd -> CBuilderCAI::GetDefaultCmd (ATTACK over an enemy for an armed builder, BuilderCAI.cpp:1353-1355) ->
-- eventHandler.DefaultCommand -> the DefaultCommand callin below, which records the pointed object and the engine's
-- command and applies the stock rule. The record's values are the callin's: Spring.GetDefaultCommand's own return is an
-- index into the GUI's command list, rebuilt by CGuiHandler::Update on a later pass, and is not read. The selection is
-- restored and the cursor returned to the centre inside the same Update, so the L blocks' fixed-frame selection
-- samples never see them. 'prime': the optional-form read of the cloaked unit at 40 (before its toggle) and of the
-- decloaked unit at 90 (after its toggle on, before its toggle off), from GameFrame - a stale first read per unit
-- shows at the record. (n03prime / n03job are declared above widget:SelectionChanged - the eleventh step.)
-- 30 Sep 2026 (review row 67): the rule is the STOCK widget's - unit_default_spy_move_cloaked.lua ('Cloaked Buildpower
-- Default Move'), which caches GetUnitStates' optional-form cloak field of the selected builders on SelectionChanged /
-- UnitCommand and makes MOVE the default from its DefaultCommand callin. The record is the final default command
-- Spring.GetDefaultCommand returns (LuaUnsyncedRead.cpp:3679-3698: the GUI's command index, the command's id and name).
-- Third step (the same day): the read runs on the PLAYER leg gui3 inside its plq0 hold (310) - paused, so no checkpoint
-- sample can see the job's selections (the second step's check failed on the gui leg's '#B PERLEG 180' selection lines),
-- with the default widget set (the stock widget among them; cmd_no_self_selection answers only for the selected unit
-- itself, cmd_guard_damaged_constructors only for REPAIR; cmd_default_set_target and gui_pip are disabled). Each read
-- waits for this widget's own SelectionChanged callin (BAR's handler delivers it to every widget in one pass, at the
-- engine's CommandsChanged of a later iteration on a rendered leg - the 4 Sep note above: 'fired on h1 but NOT on gui'
-- for a read in the next Update) and reads in the Update after it. Nothing in this file decides the rule.
-- (30 Sep 2026, second step: the lines are buffered in the job and the block written at once when the last read is done -
-- the first step wrote them as they came, an Update or more apart, and they landed in whichever checkpoint block was
-- open by then: the check failed on the base with the same lines in other blocks, runs-v3/20260930-184429-check. Each
-- read line also carries the selected unit's live wantCloak - the optional-form read the stock widget makes - and the
-- stock widget's own DefaultCommand answer asked directly ('stock=<cmd|nil>'), for the diagnosis of the first step's
-- 'default 20:Attack' on the cloaked commander. That field read nil in the second step because BAR's proxy handler has
-- no FindWidget - the oracle holds the full handler since the roster's second step, see GetInfo - so it said nothing.)
local function n03step()
	local j = n03job
	local tags = { 'plain', 'cloaked', 'decloaked' }
	if j.state == 'select' then
		local tag = tags[j.i]
		if not tag then
			Spring.SelectUnitArray(j.prev)
			debug.emulateMouseMove(math.floor(j.vsx / 2), math.floor(j.vsy / 2))
			out('#B GUIPERLEG n03')
			for _, l in ipairs(j.lines) do out(l) end
			n03job = nil
			if j.onDone then j.onDone() end
			return
		end
		local u = Spring.GetGameRulesParam('chk_n03_' .. tag)
		if u and Spring.ValidUnitID(u) then
			Spring.SelectUnitArray({ u })
			-- fifth step (30 Sep 2026): the selection the engine holds right after the call
			local got = Spring.GetSelectedUnits() or {}
			j.lines[#j.lines + 1] = fmt('n03 %s selected %d first=%s', tag, #got, tostring(got[1] or '-'))
			debug.emulateMouseMove(j.sx, j.sy)
			j.unit = u
			j.selseen = false; j.waited = 0
			j.state = 'selwait'
		else
			j.lines[#j.lines + 1] = fmt('n03 %s unavailable', tag); j.i = j.i + 1
		end
	elseif j.state == 'selwait' then
		-- this widget's SelectionChanged for the job's selection arrived (widget:SelectionChanged below): read next Update
		if j.selseen then j.state = 'read'
		else
			j.waited = j.waited + 1
			-- ninth step (30 Sep 2026): the selection the engine holds on the first three Updates of the wait
			if j.waited <= 3 then
				local got = Spring.GetSelectedUnits() or {}
				j.lines[#j.lines + 1] = fmt('n03 %s wait%d selected %d first=%s', tags[j.i], j.waited, #got, tostring(got[1] or '-'))
			end
			-- eighth step (30 Sep 2026): the handler's own selection poll after 30 Updates without a delivery (see the step's note)
			if j.waited == 30 and widgetHandler and widgetHandler.UpdateSelection then
				j.lines[#j.lines + 1] = fmt('n03 %s forced UpdateSelection', tags[j.i])
				pcall(function() widgetHandler:UpdateSelection() end)
			end
			if j.waited > 120 then j.lines[#j.lines + 1] = fmt('n03 %s no-selection-change', tags[j.i]); j.i = j.i + 1; j.state = 'select' end
		end
	elseif j.state == 'read' then
		local tag = tags[j.i]
		local hk, hv = Spring.TraceScreenRay(j.sx, j.sy)
		local idx, cid, ctype, cname = Spring.GetDefaultCommand()
		local _, _, _, _, cloak = Spring.GetUnitStates(j.unit, false, true)
		local sw = widgetHandler and widgetHandler.FindWidget and widgetHandler:FindWidget('Cloaked Buildpower Default Move')
		local stock = sw and sw.DefaultCommand and sw:DefaultCommand('unit', (hk == 'unit') and hv or nil, cid)
		j.lines[#j.lines + 1] = fmt('n03 %s hit %s:%s default %s:%s cloak=%s stock=%s', tag, tostring(hk), (type(hv) == 'table') and 'pos' or tostring(hv), tostring(cid), tostring(cname), tostring(cloak), tostring(stock))
		j.i = j.i + 1; j.state = 'select'
	end
end
local function n03read(onDone)
	local lines = {}
	for _, tag in ipairs({ 'cloaked', 'decloaked' }) do lines[#lines + 1] = fmt('n03 prime %s cloak=%s', tag, tostring(n03prime[tag])) end
	local vsx, vsy = Spring.GetViewGeometry()
	local tgt = Spring.GetGameRulesParam('chk_n03target')
	if not (tgt and Spring.ValidUnitID(tgt) and vsx and vsx > 0 and debug and debug.emulateMouseMove) then out('#B GUIPERLEG n03'); for _, l in ipairs(lines) do out(l) end; out('n03 unavailable'); if onDone then onDone() end; return end
	local x, y, z = Spring.GetUnitPosition(tgt)
	local sx, sy = Spring.WorldToScreenCoords(x, y, z)
	if not (sx and sy) then out('#B GUIPERLEG n03'); for _, l in ipairs(lines) do out(l) end; out('n03 offscreen'); if onDone then onDone() end; return end
	-- ninth step (30 Sep 2026): the handler's SelectionChanged list - its size and this widget's place in it
	local scl = widgetHandler and widgetHandler.SelectionChangedList
	if type(scl) == 'table' then
		local me = '-'
		for i, w in ipairs(scl) do if w == widget then me = tostring(i) end end
		lines[#lines + 1] = fmt('n03 sclist n=%d me=%s', #scl, me)
	else
		lines[#lines + 1] = 'n03 sclist unavailable'
	end
	n03job = { i = 1, state = 'select', sx = math.floor(sx + 0.5), sy = math.floor(sy + 0.5), vsx = vsx, vsy = vsy, prev = Spring.GetSelectedUnits() or {}, lines = lines, onDone = onDone }
end
local function runPick()
	out('#B GUIPERLEG pick')
	camLine()
	local vsx, vsy = Spring.GetViewGeometry()
	if not (vsx and vsx > 0) then out('pick unavailable'); return end
	for gx = 1, 5 do
		for gy = 1, 5 do
			local px, py = math.floor(vsx * gx / 6), math.floor(vsy * gy / 6)
			local kind, val = Spring.TraceScreenRay(px, py, false, false, false, false)
			if type(val) == 'table' then
				out(fmt('pick %d %d %s %s %s %s', px, py, tostring(kind), g(val[1]), g(val[2]), g(val[3])))
			else
				out(fmt('pick %d %d %s %s', px, py, tostring(kind), tostring(val)))
			end
		end
	end
end

-- B13 / N02 (25 Sep 2026, the player leg): the pl machine - the holds (paused until the wrapper's acknowledgement, the
-- gui2 hold machine's rule), the cell scan inside the first hold, the values and the capture of each hold. The facts:
-- pl-leg-design.md; the sources: gui_gridmenu.lua (hoverID :475, the click paths :2726-2775), unit_factory_quota.lua,
-- GuiHandler.cpp:1414-1450, KeyInput.cpp:122.
local pl = { state = nil, hold = nil, t0 = nil, cell = nil, probes = nil, pi = 0, lastProbe = nil, def = nil, fac = nil }
local plStartSent = false   -- row 29 (2 Oct 2026): the start positions placed in the pre-game, see widget:Update
local plStart = { t0 = nil, unready = false, timeout = false }
-- Review row 29 (the operator's rulings 35 and 43, 1 Oct 2026; 2 Oct 2026): BAR's 'Start Boxes' widget draws each start
-- unit as a large icon on the minimap (map_startbox.lua buildIconList: max(sx, sz) * 0.06) until the game frame it reads
-- (Spring.GetGameFrame) passes 1 (its widget:Update / DrawInMiniMap -> widgetHandler:RemoveWidget); the normal icons
-- then take over. The player leg starts under StartPosType 2, the only start type the widget loads for. The record
-- 'startbox <active at frame 1> <active after the start>' (gui3, '#B GUIPERLEG startbox'): at frame 1's GameFrame the
-- widget has read no frame above 1 yet (true); 'after the start' is read in the second Update pass after frame 2's
-- GameFrame callin - the widget's own Update of the first such pass read a frame above 1 and removed it (false on the
-- base by construction: the passes are counted, not timed; the trigger is the GameFrame callin's own frame argument,
-- not Spring.GetGameFrame). An engine whose LuaUI frame read lags the sim (the build K15-luaui-frame-read-stale-at-start:
-- 1 for frames 2-40) keeps the widget and its icons past the start ('true true'). No capture: the widget's presence is
-- the icons' presence (DrawInMiniMap is its own).
local sb = { state = nil, at1 = nil }
local function sbActive()
	local k = widgetHandler and widgetHandler.knownWidgets and widgetHandler.knownWidgets['Start Boxes']
	return k and tostring(k.active) or 'unknown'
end
-- the pause frames; a dip to speed 0.1 six frames before. 'plq5' pauses at 122, two frames after the batch at 120: the
-- stock widget's own resync of its displayed counts from the cmd descs is keyed to game seconds (gui_gridmenu.lua:1764-
-- 1775, delayRefresh) and game time stands still under the hold, so the capture shows the displayed count as the
-- UnitCommand prediction left it (the count the handover's fault doubles), not a later correction
local PL_HOLDS = { [66] = 'plq', [125] = 'plq5', [190] = 'plghost', [290] = 'plghost2', [310] = 'plq0' }   -- B17: the ghost holds
-- 5 Oct 2026: a hold requested and not yet released (pl.state is set with the pause, cleared at the release); the gadget's
-- scripted quit at 360 waits on it (chk3_oracle.lua holdPending, an XCall)
local function chkora_plPending() return pl.state ~= nil end
-- B17 / N07 (25 Sep 2026): the marker's extra field per hold - the B13 holds carry the grid cell's OCR box, the ghost holds
-- a 120 x 120 box (top-left window coordinates) around the site's screen point under the camera set at 20
local function plExtra(name)
	-- (25 Sep 2026: the ghost holds carried a 'box=' field for the wrapper's box colours / lit counts until the third
	-- form of their record; MEASURED on pin plb17c, 'box colours' of the in-LOS box read 51 against 52 - four-bit buckets
	-- over a region with a per-draw noise of one or two units a channel, stable by chance in five runs before. The ghost
	-- holds' record is the 'ghost <hold> at <labels>' line alone.)
	if name == 'plghost' or name == 'plghost2' then return nil end
	return pl.menu
end
local function plValues(tag)
	local u = pl.fac
	if not (u and Spring.ValidUnitID(u) and pl.def) then out('plq ' .. tag .. ' unavailable'); return end
	-- the build commands alone: a dequeued build stays in the factory's queue as a CMD_STOP placeholder (FactoryCAI.cpp:
	-- 255-263; measured 25 Sep 2026: six entries before and after five dequeues), the WAIT is an entry too
	local q = {}
	for _, c in ipairs(Spring.GetFactoryCommands(u, -1) or {}) do if c.id and c.id < 0 then q[#q + 1] = c.id end end
	local n = '-'
	for _, d in ipairs(Spring.GetUnitCmdDescs(u) or {}) do
		if d.id == -pl.def then n = tostring(d.params and d.params[1] or '-') end
	end
	local quotas = WG.Quotas and WG.Quotas.getQuotas and WG.Quotas.getQuotas()
	local quota = (quotas and quotas[u] and quotas[u][pl.def]) or 0
	out(fmt('plq %s queue=%d desc=%s quota=%s', tag, #q, n, tostring(quota)))
end
local function plProbes()
	-- the grid menu's default place (gui_gridmenu.lua:1640-1690: x from 0 to 0.28 of the width, the cells above the
	-- bottom-left element): a lattice over x 4-236, y 90-330 in the Lua screen's bottom-left coordinates, 12 px apart
	local t = {}
	for y = 90, 330, 12 do for x = 4, 236, 12 do t[#t + 1] = { x, y } end end
	return t
end
local function plUpdate()
	if pl.refreshOnce then
		-- (26 Sep 2026, F9: the one forced refresh; 30 Sep 2026, review row 66: as a re-selection - the grid menu re-reads the
		-- factory's queue only when a SelectionChanged brings a builder def in (gui_gridmenu.lua:3060-3064), never on an
		-- active-command change, so the fourth form's SetActiveCommand(nil) refreshed nothing and B13 passed on gui3.
		-- Sixth form, the same day: the deselection and the re-selection two Updates apart - the widget handler polls the
		-- selection only at the engine's CommandsChanged of the NEXT iteration (barwidgets.lua UpdateSelection;
		-- CGuiHandler::Update, Game.cpp:1404, before the widget Updates of :1409), so both changes inside one Update read as
		-- no change and nothing was refreshed - B13 still passed on gui3, runs-v3/20260930-183546-check)
		if pl.refreshOnce == true then
			pl.refreshOnce = 1
			if pl.fac and Spring.ValidUnitID(pl.fac) then Spring.SelectUnitArray({}) end
		elseif pl.refreshOnce == 1 then
			pl.refreshOnce = 2   -- the deselection's SelectionChanged lands before this Update
		else
			pl.refreshOnce = false
			if pl.fac and Spring.ValidUnitID(pl.fac) then Spring.SelectUnitArray({ pl.fac }) end
		end
	end
	local st = pl.state
	if not st then return end
	if st == 'pausing' then
		if select(3, Spring.GetGameSpeed()) then
			pl.t0 = Spring.GetTimer()
			if pl.hold == 'plq' and not pl.cell and debug and debug.emulateMouseMove then
				pl.probes = plProbes(); pl.pi = 0; pl.lastProbe = nil; pl.state = 'scanning'
			else
				pl.state = 'settling'
			end
		end
	elseif st == 'scanning' then
		-- the probe set in the previous Update was under the stock widget's DrawScreen since: its hoverID is that probe's
		local hov = WG['buildmenu'] and WG['buildmenu'].hoverID
		if pl.lastProbe and pl.def and hov == pl.def then
			pl.cell = pl.lastProbe
			-- the cell's bounds next: probes outward from the hit in 4-px steps, one per draw, until hoverID leaves the cell
			pl.rect = { x0 = pl.cell[1], x1 = pl.cell[1], y0 = pl.cell[2], y1 = pl.cell[2] }
			pl.edge = 1; pl.edgeProbe = nil
			pl.state = 'edges'
		elseif pl.pi >= #pl.probes then
			out('#B PLPERLEG scan'); out('plscan notfound')
			pl.t0 = Spring.GetTimer()
			pl.state = 'settling'
		else
			pl.pi = pl.pi + 1
			local p = pl.probes[pl.pi]
			pl.lastProbe = p
			debug.emulateMouseMove(p[1], p[2])
		end
	elseif st == 'edges' then
		-- four edges in turn (left, right, down, up): the last probe's hover is read now; still the cell -> extend and probe
		-- 4 px further; left the cell -> the edge is the last extent, next edge
		local hov = WG['buildmenu'] and WG['buildmenu'].hoverID
		local r = pl.rect
		if pl.edgeProbe and hov == pl.def then
			if pl.edge == 1 then r.x0 = pl.edgeProbe[1] elseif pl.edge == 2 then r.x1 = pl.edgeProbe[1] elseif pl.edge == 3 then r.y0 = pl.edgeProbe[2] else r.y1 = pl.edgeProbe[2] end
		elseif pl.edgeProbe then
			pl.edge = pl.edge + 1; pl.edgeProbe = nil
		end
		if pl.edge > 4 then
			local vsx, vsy = Spring.GetViewGeometry()
			out('#B PLPERLEG scan'); out(fmt('plscan found %d x %d', r.x1 - r.x0, r.y1 - r.y0))
			pl.cell = { math.floor((r.x0 + r.x1) / 2), math.floor((r.y0 + r.y1) / 2) }
			-- the OCR box, top-left window coordinates: the cell's left half, its full height
			pl.menu = fmt('menu=%d,%d,%d,%d', r.x0, math.max(0, (vsy or 0) - r.y1), math.max(1, math.floor((r.x1 - r.x0) / 2)), math.max(1, r.y1 - r.y0))
			pl.state = 'quota'
		else
			local p
			if pl.edge == 1 then p = { (pl.edgeProbe and pl.edgeProbe[1] or r.x0) - 4, pl.cell[2] }
			elseif pl.edge == 2 then p = { (pl.edgeProbe and pl.edgeProbe[1] or r.x1) + 4, pl.cell[2] }
			elseif pl.edge == 3 then p = { pl.cell[1], (pl.edgeProbe and pl.edgeProbe[2] or r.y0) - 4 }
			else p = { pl.cell[1], (pl.edgeProbe and pl.edgeProbe[2] or r.y1) + 4 } end
			if p[1] < 0 or p[2] < 0 or p[1] > 799 or p[2] > 599 then pl.edge = pl.edge + 1; pl.edgeProbe = nil
			else pl.edgeProbe = p; debug.emulateMouseMove(p[1], p[2]) end
		end
	elseif st == 'quota' then
		-- quota mode is on (the toggle at 50): one left press on the cell sets the quota to 1 (gui_gridmenu.lua:2726-2735);
		-- the cursor parked at the bottom centre after it, so no tooltip stands at the capture
		debug.emulateMouseMove(pl.cell[1], pl.cell[2])
		debug.emulateMousePress(1); debug.emulateMouseRelease(1)
		local vsx = Spring.GetViewGeometry()
		debug.emulateMouseMove(math.floor((vsx or 800) / 2), 5)
		pl.t0 = Spring.GetTimer()
		pl.state = 'settling'
	elseif st == 'settling' then
		if Spring.DiffTimers(Spring.GetTimer(), pl.t0) > 0.4 then
			out('#B PLPERLEG ' .. pl.hold)
			plValues(pl.hold)
			-- the ghost holds (25 Sep 2026, third form): the site as A (= M = B) goes with the marker, for the wrapper's
			-- grey-blob measure ('ghost <hold> at ...'); no C
			if pl.hold == 'plghost' or pl.hold == 'plghost2' then
				chkora_cap(pl.hold, 500, 1900, 500, 1900, nil, nil, nil, nil, plExtra(pl.hold))
			else
				chkora_cap(pl.hold, nil, nil, nil, nil, nil, nil, nil, nil, plExtra(pl.hold))
			end
			pl.t0 = Spring.GetTimer()
			pl.state = 'capturing'
		end
	elseif st == 'capturing' then
		local released = VFS.FileExists('chk_ack_' .. pl.hold .. '.txt', VFS.RAW)
		if not released and Spring.DiffTimers(Spring.GetTimer(), pl.t0) > 60 then Spring.Echo('chkora:hold-timeout ' .. pl.hold); released = true end
		if released then
			if pl.hold == 'plq0' then
				-- N03 (30 Sep 2026, third step): the default-command reads inside this hold, after its capture - the camera over
				-- the scene's solar (OverheadController: px / pz is the ground point under the view's centre, so the solar sits
				-- at the centre, clear of the profiler overlay at x 0.6-0.99 and the stock panels), the job once it settled
				-- (the camJob rule), and the release when the job is done
				Spring.SetCameraState({ mode = 1, px = 60, py = 0, pz = 2820, height = 500, angle = 0.25, flipped = -1 }, 0)   -- (1 Oct 2026: the scene's spot on the hill, see chk3_oracle.lua 'pl-n03')
				camJob = { name = 'n03', fn = function() n03read(function() Spring.SendCommands('pause'); Spring.SendCommands('setspeed 1'); pl.state = nil end) end }
				pl.state = 'n03'
			else
				Spring.SendCommands('pause'); Spring.SendCommands('setspeed 1')
				pl.state = nil
			end
		end
	end
end
local function plFrame(f)
	-- B17: the camera over the ghost site from 20 (an overhead view at height 500; the B13 menu is screen-space)
	-- (25 Sep 2026: pz 1970, so the ghost site draws ~100 px above the view's centre, clear of the stock pause text)
	if f == 20 then Spring.SetCameraState({ mode = 1, px = 500, py = 0, pz = 1970, height = 500, angle = 0.25, flipped = -1 }, 0) end
	if f == 40 then
		pl.fac = Spring.GetGameRulesParam('chk_plfactory')
		if pl.fac and Spring.ValidUnitID(pl.fac) then
			Spring.SelectUnitArray({ pl.fac })
			local ud = UnitDefs[Spring.GetUnitDefID(pl.fac)]
			local bo = ud and ud.buildOptions or {}
			pl.def = bo[1]   -- the factory's first build option
		end
	end
	if f == 50 and pl.fac and GameCMD and GameCMD.QUOTA_BUILD_TOGGLE then Spring.GiveOrderToUnit(pl.fac, GameCMD.QUOTA_BUILD_TOGGLE, { 1 }, 0) end
	if f == 100 and pl.fac and GameCMD and GameCMD.QUOTA_BUILD_TOGGLE then Spring.GiveOrderToUnit(pl.fac, GameCMD.QUOTA_BUILD_TOGGLE, { 0 }, 0) end
	-- N03 (30 Sep 2026, third step): the prime reads - the cloaked commander at 40 (before its toggle at 80), the decloaked
	-- one at 90 (after its toggle on, before its toggle off at 100) - a stale first read per unit shows at the plq0 read
	if f == 40 or f == 90 then
		local tag = (f == 40) and 'cloaked' or 'decloaked'
		local u = Spring.GetGameRulesParam('chk_n03_' .. tag)
		if u and Spring.ValidUnitID(u) then
			local _, _, _, _, cloak = Spring.GetUnitStates(u, false, true)
			n03prime[tag] = cloak
		end
	end
	if f == 120 then
		out('#B PLPERLEG batch')
		local idx = pl.def and Spring.GetCmdDescIndex(-pl.def)
		if idx then Spring.SetActiveCommand(idx, 1, true, false, false, false, false, true); out('plbatch sent') else out('plbatch unavailable') end
	end
	-- (25 Sep 2026, fourth form: no refresh of the scene's own between the batch and the plq5 hold - the stock widget's
	-- count after the batch is 5 either way, and a UnitCommand callin one frame late adds its prediction on top of that
	-- count; a re-selection at 122-123 wiped it before the hold. The dip at 119 keeps the order's landing at 121.)
	-- 26 Sep 2026 (F9): MEASURED against the delayed-UnitCommand build - the scene's record did not move: the stock grid menu
	-- PREDICTS the queue change in widget:UnitCommand and resyncs only on refreshCommands (an active-command change, a
	-- selection change; its 500 ms clock is commented out, gui_gridmenu.lua:2941-2970), so the count doubles only when a
	-- refresh lands BETWEEN the order's execution (121) and a late notification (122): the refresh reads the live queue
	-- (5), the late prediction adds 5. One refresh is forced here: the factory deselected and re-selected in the first
	-- Update after frame 121 (the dip's 0.1 speed leaves ~0.3 s of Updates before 122; 30 Sep 2026: the fourth form
	-- cleared the active command instead, which the grid menu ignores - see plUpdate), nothing else touches it until the
	-- plq5 capture, and the build option is re-activated at 130 (after the hold) for the quota presses. Base: 5 (one
	-- refresh of a correct count); a port delivering the callin late: 10.
	if f == 121 then pl.refreshOnce = true end
	if f == 130 and pl.def then local idx = Spring.GetCmdDescIndex(-pl.def); if idx then Spring.SetActiveCommand(idx) end end
	if (f == 180 or f == 200 or f == 220 or f == 240 or f == 260 or f == 280) and pl.cell and debug and debug.emulateMousePress then
		debug.emulateMouseMove(pl.cell[1], pl.cell[2])
		debug.emulateMousePress(3); debug.emulateMouseRelease(3)
		local vsx = Spring.GetViewGeometry()
		debug.emulateMouseMove(math.floor((vsx or 800) / 2), 5)   -- parked: no tooltip at the captures
	end
	for pf, name in pairs(PL_HOLDS) do
		if f == pf - 6 then Spring.SendCommands('setspeed 0.1') end
		if f == pf then Spring.SendCommands('pause'); pl.hold = name; pl.state = 'pausing'; pl.t0 = Spring.GetTimer() end
	end
end

function widget:Update()
	if PACE_LEG then return end   -- the 60% leg: nothing of this widget's
	if not (GUI2_LEG or PL_LEG or CLIENT_LEG) then   -- the legs that take the paused END read (h1/h4/h32/gui/sv/hc)
		local _, _, paused = Spring.GetGameSpeed()
		if (PAIR_HOST and endReadArmed()) or (not PAIR_HOST and paused and (Spring.GetGameFrame() or 0) >= END_FRAME) then
			if not endPauseT0 then endPauseT0 = Spring.GetTimer()
			elseif Spring.DiffTimers(Spring.GetTimer(), endPauseT0) > END_READ_BACKSTOP then
				Spring.Echo('chkora:endread-backstop ' .. tostring(Spring.GetGameFrame()))
				recp('Console chkora:endread-backstop')   -- recorded here: AddConsoleLine would not deliver it before the quit
				endPauseT0 = nil
				Spring.SendCommands('quitforce')
			end
		else endPauseT0 = nil end
	end
	-- Review row 29 (the operator's rulings 49, 53, 57 and 61, 2 Oct 2026): the player leg's two start positions, placed in
	-- the pre-game (gui3 runs under StartPosType 2 now, see chk3-startscript-gui3.txt) on the spots the script gave before.
	-- The AI's (team 1) once, with BAR's 'aiPlacedPosition' message (game_initial_spawn.lua:373-400; allow_enemy_ai_spawn_
	-- placement on; an AI's placement is not held by the draft order). The player's own is held by BAR's draft order
	-- (draft_mode 'random' by default under StartPosType 2: Draft_PreAllowStartPosition refuses a placement until the
	-- allyteam is in game - the stock draft widget sends 'i_have_joined_fair' at a wall-clock timeout (gui_pregameui_draft.
	-- lua:1109-1111), and the gadget's InitDraftOrderData opens the gate (game_draft_spawn_order.lua:264) and then sends
	-- the widgets 'DraftOrderAllyTeamJoined <allyteam>' (:317)). So the placement is sent exactly twice, each on the
	-- game's own event: unready once that message has arrived (widget:RecvLuaMsg; the gate was opened before it was
	-- sent, and the placement goes out after it), and ready once BAR's readyState for this player reads 4
	-- (READYSTATE_PLACED_UNREADY: the placement accepted, AllowStartPosition). The server starts the game only after the
	-- ready placement, so both positions are in before the start by construction, and the net record's STARTPOS count is
	-- fixed (MEASURED 2 Oct 2026: the earlier form re-sent the unready placement every 15 Updates until it was accepted,
	-- and the count followed the wall clock - n=13 in runs 20261002-183731 / 184204, n=12 in 184635). A wait on the
	-- game's own flow: a stall past 60 s sends ready anyway and leaves a loud line.
	if PL_LEG and not plStartSent and (Spring.GetGameFrame() or 0) <= 0 then
		if not plStart.t0 then
			plStart.t0 = Spring.GetTimer()
			Spring.SendLuaRulesMsg('aiPlacedPosition:1:4800:1200')
		end
		local gy = Spring.GetGroundHeight(1500, 1200) or 0
		if Spring.GetGameRulesParam('player_' .. tostring(Spring.GetMyPlayerID()) .. '_readyState') == 4 then
			plStartSent = true
			Spring.RequestStartPosition(1500, gy, 1200, true)
		elseif Spring.DiffTimers(Spring.GetTimer(), plStart.t0) > 60 then
			plStartSent = true
			plStart.timeout = true
			Spring.Echo('chkora:plstart-timeout')
			Spring.RequestStartPosition(1500, gy, 1200, true)
		elseif plAllyJoined and not plStart.unready then
			plStart.unready = true
			Spring.RequestStartPosition(1500, gy, 1200, false)
		end
	end
	-- Review row 29: the Start Boxes widget's state after its first Update past the start (see sb above): the pass after
	-- frame 2's GameFrame callin is the one in which that widget, updating after this one (layer -1000000 runs first),
	-- reads a frame above 1 and queues its removal (performed when the pass ends); the read is taken in the next pass
	if PL_LEG and sb.state == 'armed' then
		sb.state = 'passed'
	elseif PL_LEG and sb.state == 'passed' then
		sb.state = 'done'
		out('#B GUIPERLEG startbox')
		out(fmt('startbox %s %s', sb.at1 or 'unread', sbActive()))
		if plStart.timeout then out('startbox placement timeout') end   -- (loud: the player's placement was never accepted before 60 s)
	end
	if PL_LEG then plUpdate() end
	if n03job then n03step() end   -- N03: the two-Update reads (see n03step)
	if GUI2_LEG then k17read('Update'); k08updSeen = true end
	if not camJob then return end
	-- the END rule, except for the hold's own job: the END pause lands ~30 frames past 4800 at speed 20 (MEASURED 2 Oct
	-- 2026, gui-console.txt 'ChkRunner paused the game' at f=4830), so the first Update after the boxlate job's set at
	-- 4799 already sees a frame past END; the job runs during the hold (its content is static) and before the hold's
	-- quit: the pause lands no earlier than the iteration after its send, the END read quits two or more iterations
	-- after the landing, and the job runs at the second settled Update after 4799.
	if (Spring.GetGameFrame() or 0) > END_FRAME and camJob.name ~= 'boxlate' then camJob = nil; return end
	local cx, cy, cz = Spring.GetCameraPosition()
	local dx, dy, dz = Spring.GetCameraDirection()
	local l = camJob.last
	if l and l[1] == cx and l[2] == cy and l[3] == cz and l[4] == dx and l[5] == dy and l[6] == dz then
		local job = camJob
		camJob = nil
		job.fn()
	else
		camJob.last = { cx, cy, cz, dx, dy, dz }
	end
end

-- REC_LAST (see quitPassed): the cut at the end of that frame's simulation, before the client takes any later message
if REC_LAST then
	function widget:GameFramePost(f) if f >= REC_LAST then quitPassed = true end end
end
function widget:GameFrame(f)
	if (QUIT_FRAME > 0 and f > QUIT_FRAME) or (CLIENT_LEG and f > END_FRAME) or (REC_LAST and f > REC_LAST) then quitPassed = true; return end
	-- Review row 29: the Start Boxes widget's state at frame 1, and the arming of the read after the start (see sb)
	if PL_LEG and f == 1 then sb.at1 = sbActive() end
	if PL_LEG and f == 2 and sb.state == nil then sb.state = 'armed' end   -- (gui2: nothing past its 1020 hold, whose release quits the leg)   -- past the scripted quit (or the rejoined client's END): see quitPassed
	if GUI2_LEG then
		k17last = f
		-- heavy-max (30 Sep 2026): every unit selected for the draws of 57-92, none for 20-55 (see drawsLine); cleared
		-- before the 'spawned' dip (95) and the churn's first selection (121)
		if f == 56 then Spring.SelectUnitArray(Spring.GetAllUnits() or {}) elseif f == 93 then Spring.SelectUnitArray({}) end
		if f == 120 or f == 240 or f == 360 or f == 600 or f == 800 or f == 1000 then local m = Spring.GetLuaMemUsage and Spring.GetLuaMemUsage(); if m then Spring.Echo(fmt('chkgui2dbg luamem f=%d %.0f MB (diagnostic, no record)', f, m / 1024)) end end
		k08n = k08n + 1; k08buf[k08n] = fmt('k08 %d draw=%d update=%d', f, k08drawing and 1 or 0, k08updSeen and 1 or 0)
	end
	if PACE_LEG then return end   -- the 60% leg: no record of this widget's
	if PL_LEG then plFrame(f) end   -- B13 (25 Sep 2026): the player leg's inputs and holds
	if not PL_LEG then   -- pl (25 Sep 2026): none of the normal legs' inputs on the player leg (nor on the 60% leg, which returned above)
	-- The AI half of the C2 finding (26 Sep 2026): the reading AI (ChkAI, tools\chkai) runs on team 0 of the SECOND game from
	-- that game's start script (chk3-run.ps1 Init-LegDir; the runtime attach at 601/603 went the same day) and reads at
	-- 300-640 on its own, logging 'chkora:ai' console lines this widget records; nothing else of it lives here.
	if f == 100 and not GUI2_LEG then Spring.SendCommands('debug 1') end   -- gui2 (16 Sep 2026): no profiler overlay, its captures must stay clear
	-- D1 (reviewer table, reopened 25 Sep 2026): 'luarules ucallins' TWICE in the same frame on every frame of 1801-1860
	-- (cheats are on from 730): the handler toggles the unsynced LuaRules event client (SyncedGameCommands.cpp:365-380),
	-- a pair inside one frame is a remove and a re-add and the stock engine shows no change. Sent from THIS widget, not
	-- the toggled gadget: measured in a paused check, a suspension inside the window let the server's frame boundary
	-- fall between a pair's two sends, the gadget stayed without its client for a frame, its GameFrame never ran and
	-- that frame's sends were lost (48 id54 packets short in h4's net record). LuaUI keeps sending whatever the toggle
	-- does to the gadget, so the count of sends is fixed. The gadget's 'luagaia reloadunsynced' at 1901 stays there.
	if f >= 1801 and f <= 1860 and not GUI2_LEG and not CLIENT_LEG then
		Spring.SendCommands('luarules ucallins'); Spring.SendCommands('luarules ucallins')
	end
	-- B14 / N03 (25 Sep 2026; 30 Sep 2026, third step): the read lives on the player leg gui3 now (plFrame's prime reads at
	-- 40 / 90, the plq0 hold's release) - the gui leg's camera at 20, its primes and its read at 98 went with it; the
	-- toggle on at 80, off at 100 and the removal at 590 are the gadget's.
	-- (30 Sep 2026, third step: the prime reads at 40 / 90 and the read job live on the player leg now - plFrame and the plq0
	-- hold's release; the gui leg and the clients read nothing, and the headless legs write no block)
	-- box window, before the pick; across the LuaUI reload and the minimise). Nothing of it is recorded: the sync and
	-- exit-code arms carry the verdict (FW-W7 pattern). IShowInfoTexActionExecutor::SetMode enables it,
	-- 'showstandard' disables every overlay (UnsyncedGameCommands.cpp:2146-2170).
	if not GUI2_LEG and not HEADLESS_LEG then
		if f == 1200 then Spring.SendCommands('showpathtraversability') end
		if f == 4480 then Spring.SendCommands('showstandard') end   -- (2 Oct 2026, ruling 58: 4400 -> 4480 with the speed-1 window, for B8's floor)
		-- B19 / N09 (24 Sep 2026): the legacy model drawer ('unitdrawer 0 0' = GLSL legacy path, single-threaded;
		-- ModelDrawer.h:27, UnsyncedGameCommands.cpp:447) over the same stretch, back to the default selection and
		-- the multithreaded drawer at 4400 ('unitdrawer 2 1'). Nothing recorded: the sync and exit-code arms.
		if f == 1200 then Spring.SendCommands('unitdrawer 0 0') end
		if f == 4400 then Spring.SendCommands('unitdrawer 2 1') end
		-- B8 / B16 floors (review rows 51 and 69; the operator's ruling 33, 1 Oct 2026): their race triggers run once per DRAW
		-- - the overlay's update (CPathTexture::Update, one per draw with a selection or a placement while the overlay is
		-- rendered) and the queued-build preview walk (CGuiHandler::DrawMapStuff over the selected builders) - and this leg
		-- draws about ten times a second while it sims behind its speed-20 server (the net-drain budget starves the draw:
		-- 810 updates over 1300-4400, 645 walks over 2000-4000 in the counter run of 30 Sep 2026). At speed 1 the sim has
		-- slack and the loop draws ~31 times a second (measured 1 Oct 2026: 2289 updates over 1870-4100), so the overlay's
		-- own frames 1200-4400 at speed 1 (the operator's ruling 40: inside the overlay's frames, no more) put both windows
		-- at 3000+ per check (measured with the counter build). Nothing of
		-- this leg's records reads the draw rate. The speed change itself is the gadget's (chk3_oracle.lua, after its f=1
		-- 'setspeed 20'), sent on every host leg: a speed change is a USER_SPEED net message and the NET record is compared
		-- across h1/h4/h32/gui (measured: sent from here alone, 'net|#B NET 19' parted h1 and gui, n=3 against n=1).
	end
	-- B20 / N10 (25 Sep 2026, gui2): the overhead camera over the transport strip at 316; from 318 to 358 every live
	-- team-1 transport selected and the cursor over the lowest-id one (the gadget removes the four lowest ids each
	-- frame from 319 to 358, the cargo with them); the selection cleared and the cursor parked at 359. The stock
	-- widgets' handling of a loaded transport dying selected and hovered is what row 339's Console record and the
	-- callin lines watch.
	-- (25 Sep 2026: the window moved past the 9q hold's latest landing, 305 + two steps, so the transports' creation
	-- and the deaths never interleave with the '9r' creation's RNG draw at a net-timed frame)
	if GUI2_LEG and f == 316 then
		Spring.SetCameraState({ mode = 1, px = 1560, py = 0, pz = 8600, height = 900, angle = 0.25, flipped = -1 }, 0)
	end
	if GUI2_LEG and f >= 318 and f <= 358 then
		local td = UnitDefNames and UnitDefNames['armatlas']
		local ts = td and Spring.GetTeamUnitsByDefs(1, td.id) or {}
		if #ts > 0 then
			table.sort(ts)
			Spring.SelectUnitArray(ts)
			local x, y, z = Spring.GetUnitPosition(ts[1])
			local vsx, vsy = Spring.GetViewGeometry()
			if x and vsx and vsx > 0 and debug and debug.emulateMouseMove then
				local sx, sy = Spring.WorldToScreenCoords(x, y, z)
				-- bottom-left y, as WorldToScreenCoords gives it (LuaDebugExtra.cpp:179-193): the first form passed
				-- vsy - sy and the cursor was mirrored off the transport (found 25 Sep 2026 on the N03 read)
				if sx and sy then debug.emulateMouseMove(math.floor(sx + 0.5), math.floor(sy + 0.5)) end
			end
		end
	end
	if GUI2_LEG and f == 359 then
		Spring.SelectUnitArray({})
		local vsx, vsy = Spring.GetViewGeometry()
		if vsx and vsx > 0 and debug and debug.emulateMouseMove then debug.emulateMouseMove(math.floor(vsx / 2), math.floor(vsy / 2)) end
	end
	-- B18 / N08 (25 Sep 2026): after the game over of 400 the stock autoquit widget quits 12 s later unless the mouse
	-- moved, and then 60 s after the last move (cmd_autoquit.lua:48-73): a cursor move every 30 frames from 410 to the
	-- quit keeps gui2 alive through the 720 hold; the cursor parks at the bottom centre, off the box and the player list
	-- B11 / C2-VIEW (25 Sep 2026, gui2): the selection ring's unit selected at 445 (the 'c2select' hold, 471 since 30 Sep
	-- 2026) and the selection cleared at 500 (the 'c2select2' hold, 522) - a real selection through the public API; the
	-- stock widget that draws the graphic for the selection and follows the unit is Attack Range GL4 (its nano ring,
	-- centred on the engine's per-unit uniform drawPos; review row 62, the wrapper's 'ring' measure)
	-- (sixth form: the cursor parked at the bottom centre for the c2 holds - at the view's centre it hovered the scenes'
	-- units and the stock widgets drew a range circle for the unit under it)
	if GUI2_LEG and f == 362 and debug and debug.emulateMouseMove then local vsx = Spring.GetViewGeometry(); if vsx and vsx > 0 then debug.emulateMouseMove(math.floor(vsx / 2), 5) end end
	if GUI2_LEG and f == 445 then local u = Spring.GetGameRulesParam('chk_c2sel'); if u and u > 0 then Spring.SelectUnitArray({ u }) end end
	if GUI2_LEG and f == 500 then Spring.SelectUnitArray({}) end
	-- (25 Sep 2026: from 770, the game over having moved to 760)
	if GUI2_LEG and f >= 770 and f % 30 == 20 then
		local vsx, vsy = Spring.GetViewGeometry()
		if vsx and vsx > 0 and debug and debug.emulateMouseMove then debug.emulateMouseMove(math.floor(vsx / 2) + ((f % 60 == 20) and 0 or 8), 5) end
	end
	-- B18 / N08 (25 Sep 2026): what a player does after the game over - the stock awards panel's 'Show Graphs' button
	-- (gui_awards.lua:306-316: 'endgraph 2', the panel closed; its layout for the 800 x 600 view: scale 0.814, the panel
	-- 716 x 423 at 42/88, the button x 551-645 and y 124-146, bottom-left coordinates) at 480, then the engine box's
	-- 'Team stats' tab (EndGameBox.cpp:59-62: 0.30-0.40 x 0.72-0.75 of the view; the release sets dispMode 1, :174-175:
	-- the graph drawn over its paper texture, the texture the row is about) at 520; the cursor parked at the bottom
	-- centre at 560. Presses go to LuaUI first (MouseHandler.cpp:375), so the panel takes the first click; with it
	-- closed the box takes the second (an input receiver at the view's centre).
	-- B18 / N08 (25 Sep 2026, with B11): the game over at 760, the speed 1 sent at 780 (it lands by ~810, the server's
	-- lead at speed 20); the awards panel's 'Show Graphs' button clicked at 920, the engine box's 'Team stats' tab at
	-- 945, the cursor parked at 960 - FIXED FRAMES: the box takes its content at its creation, and the teams' statistics
	-- history grows by an entry every 15 game seconds (450 frames: 900 lies inside this block; Team.cpp:421), so the
	-- click must land on the same side of that entry in every run. MEASURED: a click by wall time (3 s after the
	-- GameOver callin) created the box at 783 in the paused check against 887 in its baseline, and the graph's axis
	-- ended at 00:22 against 00:33 ('endgraph sat' 1520 against 1806). A fixed frame is at least 3.6 s of wall time
	-- after the game over here (the panel was up 2.7 s after it in the pinned runs), and a suspension never moves a
	-- frame. The dip at 974 and the hold at 980 follow (chk3_oracle.lua), the quit at 1040.
	-- (26 Sep 2026: the game over at 810; the speed-1 command sent at 830 lands ~860; the clicks 100 / 125 / 140 frames
	-- after that landing - 3.3 / 4.2 / 4.7 s of wall time, the stock awards panel is up ~2.7 s after the game over - the
	-- dip at 1014, the hold at 1020, the quit at 1040: LuaUI runs out of its memory at ~1055 whatever the game over's
	-- frame, measured 26 Sep 2026)
	if GUI2_LEG and (f == 960 or f == 985 or f == 1000) and debug and debug.emulateMouseMove and debug.emulateMousePress then
		local vsx, vsy = Spring.GetViewGeometry()
		if vsx and vsx > 0 then
			if f == 960 then debug.emulateMouseMove(600, 135); debug.emulateMousePress(1); debug.emulateMouseRelease(1) end
			if f == 985 then debug.emulateMouseMove(280, 441); debug.emulateMousePress(1); debug.emulateMouseRelease(1) end
			if f == 1000 then debug.emulateMouseMove(math.floor(vsx / 2), 5) end
		end
	end
	if GUI2_LEG and f == 335 then
		-- B2 / K09: the fence (see k09inside above); the selection is the churn's group of f=330
		k09inside = true
		rec('k09 begin')
		local okMove = Spring.SetActiveCommand('move')
		local okClear = Spring.SetActiveCommand(nil)
		rec(fmt('k09 end move=%s clear=%s', tostring(okMove), tostring(okClear)))
		k09inside = false
	end
	-- R1-073 (6 Sep 2026): scripted camera mode changes at fixed frames, transition
	-- time 0, so the 'cam' line in projectDraw is a live record that changes on a
	-- schedule; modes 4, 1 and 3 are the engine's controller numbers (CameraHandler).
	-- 7 Sep 2026: the f=1000 change is the box camera (mode 1, overhead above the Gaia
	-- group of chk3_oracle.lua 'box-gaia-group'), so the box window never straddles a
	-- scheduled change and nothing has to be restored on a draw-timed frame; the free
	-- controller (4) moved to f=700.
	if f == 700 then Spring.SetCameraState({ mode = 4 }, 0) end
	if f == 1000 then Spring.SetCameraState(BOX_CAM, 0) end
	if f == 1300 then Spring.SetCameraState({ mode = 3 }, 0) end
	-- 16 Sep 2026, gui2 only: the overhead camera over the two 9q units (chk3_oracle.lua Q9, created on gui2 at
	-- f=120) before the f=206 hold, so the wrapper's external capture of that held frame shows both units near
	-- the screen centre, clear of every overlay (gui2 never enables the profiler, see f=100 above).
	if f == 196 and GUI2_LEG then
		Spring.SetCameraState({ mode = 1, px = 352, py = 0, pz = 8650, height = 400, angle = 0.25, flipped = -1 }, 0)
	end
	-- N2-016 (7 Sep 2026): the drag box runs on the draw path (widget:Update, runBox) once the
	-- applied camera has settled; the job starts at f=1021, after team 0's death (S 1020), so
	-- the local player spectates with full select at every frame the Update can land on.
	-- 30 Sep 2026: not on gui2 - its 1020 hold's second capture (c2freeze) leaves the camera over the plate unit, which
	-- alternates along z every frame to the quit, so a box there catches it by the frame's parity (measured: boxBunits
	-- 12278 in one run, boxAunits 12278 in the next); the box record on gui2 only existed since its quit moved past 1021
	if f == 1021 and not GUI2_LEG then camJob = { name = 'box', fn = runBox } end
	-- N05 drag-select (2 Oct 2026): the second box over the late teeth - the camera back on the pocket at 4790, the job
	-- at 4799, run by the END hold's Updates (the hold keeps the camera where it is; nothing of the gui leg's END read
	-- is a capture; the job is exempt from widget:Update's END rule, see there). Not on gui2 (its game ends at 1050).
	if f == 4790 and not GUI2_LEG then Spring.SetCameraState(BOX_CAM, 0) end
	if f == 4799 and not GUI2_LEG then camJob = { name = 'boxlate', fn = runBoxLate } end
	-- R1-015 (7 Sep 2026): at f=4561 the overhead camera is put 400 elmos above the late
	-- Gaia jammer's spot (chk3_oracle.lua 'late-jammer', created at f=4560; the map's feature
	-- column is there too - measured 83 features and no other unit in x < 1200, z 9800-11000
	-- from f=4560 to END), looking almost straight down (OverheadController: px/pz is the
	-- ground point under the view centre, dir = (0, -cos angle, -sin angle)); the pick grid
	-- runs on the draw path (widget:Update, runPick) once the applied camera has settled,
	-- and everything under it is the same at every frame from 4561 to END.
	if f == 4561 then Spring.SetCameraState(PICK_CAM, 0); camJob = { name = 'pick', fn = runPick } end
	-- B16 / N06 (24 Sep 2026, gui leg): the queue key 'held' over the selected Gaia builder of chk3_oracle.lua
	-- 'shift-builder' (its spot: see the gadget) from the settled camera of f=2000 to f=4000 while the gadget appends to its queue every
	-- frame. The queue-key state comes from the gui leg's config (InvertQueueKey = 1, chk3-run.ps1): an emulated Shift
	-- never becomes the modifier (KeyInput::Update takes keyMods from the physical SDL state; measured 25 Sep 2026, the
	-- held-Shift build passed with debug.emulateKeyPress(304)). The selection and the cursor are engine state, so the
	-- LuaUI reload at 1400 (before) and the minimise at 1500 (before) do not touch them. Nothing recorded: the sync and
	-- exit-code arms.
	-- the selection itself changes on EVERY leg (the L blocks' 'selected' flags are compared across legs, h1/gui:
	-- measured 25 Sep 2026, a gui-only selection parted the gui leg from h1 from L 2040); camera, cursor and key gui-only
	if f == 2000 and not GUI2_LEG then
		local b = Spring.GetGameRulesParam('chk_shiftbuilder')
		if b and Spring.ValidUnitID(b) then Spring.SelectUnitArray({ b }) end
	end
	if f == 2000 and not GUI2_LEG and not HEADLESS_LEG then
		Spring.SetCameraState({ mode = 1, px = 9760, py = 0, pz = 5612, height = 600, angle = 0.25, flipped = -1 }, 0)
		camJob = { name = 'shift', fn = function()
			local b = Spring.GetGameRulesParam('chk_shiftbuilder')
			local vsx, vsy = Spring.GetViewGeometry()
			if not (b and Spring.ValidUnitID(b) and vsx and vsx > 0 and debug and debug.emulateMouseMove) then return end
			local x, y, z = Spring.GetUnitPosition(b)
			local sx, sy = Spring.WorldToScreenCoords(x, y, z)
			-- bottom-left y, as WorldToScreenCoords gives it (LuaDebugExtra.cpp:179-193); the first form passed vsy - sy
			if sx and sy then debug.emulateMouseMove(math.floor(sx + 0.5), math.floor(sy + 0.5)) end
			-- N06's mechanism is the queued-build PREVIEW: the walk over the selected builders' live queues
			-- (GuiHandler.cpp:3852-3874) runs only while a build command is active and the queue key is on. The
			-- builder's dragon's-teeth option is activated here (SetActiveCommandByAction), the cursor stays on the map.
			Spring.SetActiveCommand('buildunit_armdrag')
		end }
	end
	-- rows 82 / 84 (30 Sep 2026): the placement click, 200 frames before the window's end at 4000 (a resumed client runs at
	-- most ~60 buffered frames before its next draw pass), from the draw path once the camera of 2000 is settled (the
	-- camJob pattern), pressed and released in one call at a fixed ground point west of the builder, the cursor then
	-- back on the builder where the B16 job left it. Headless legs: no view, no click, no block.
	if f == 3800 and not GUI2_LEG and not HEADLESS_LEG and debug and debug.emulateMouseMove and debug.emulateMousePress then
		camJob = { name = 'order', fn = function()
			local b = Spring.GetGameRulesParam('chk_shiftbuilder')
			local vsx, vsy = Spring.GetViewGeometry()
			if not (b and Spring.ValidUnitID(b) and vsx and vsx > 0) then out('#B GUIPERLEG order'); out('order unavailable'); return end
			-- the first free spot (TestBuildOrder 2, the GUI's own test: GuiHandler.cpp:2260 TestUnitBuildSquare) of a fixed list
			-- beside the builder (40 elmos east first), its screen point inside x 0.35-0.58 and y 0.3-0.7 of the view: left of
			-- the profiler overlay ('debug 1' at 100 claims x 0.6-0.99, ProfileDrawer.cpp:613-621), which takes the press
			-- before the GUI; measured 30 Sep 2026 (runs-v3/20260930-125237-check: 9800,5612 free at 448,301 of 800x600)
			local wx, wz
			local wid = UnitDefNames.armdrag and UnitDefNames.armdrag.id
			local cands = { { 9800, 5612 }, { 9840, 5612 }, { 9800, 5572 }, { 9800, 5652 }, { 9720, 5612 }, { 9760, 5572 }, { 9760, 5652 } }
			for _, c in ipairs(cands) do
				local t = wid and Spring.TestBuildOrder(wid, c[1], Spring.GetGroundHeight(c[1], c[2]) or 0, c[2], 0)
				local cx, cy = Spring.WorldToScreenCoords(c[1], Spring.GetGroundHeight(c[1], c[2]) or 0, c[2])
				Spring.Echo(fmt('chkorderdbg spot %d,%d test %s screen %s,%s', c[1], c[2], tostring(t), tostring(cx and math.floor(cx)), tostring(cy and math.floor(cy))))
				if t == 2 and not wx and cx and cy and cx > 0.35 * vsx and cx < 0.58 * vsx and cy > 0.3 * vsy and cy < 0.7 * vsy then wx, wz = c[1], c[2] end
			end
			if not wx then out('#B GUIPERLEG order'); out('order no free spot'); return end
			local sx, sy = Spring.WorldToScreenCoords(wx, Spring.GetGroundHeight(wx, wz) or 0, wz)
			local _, acmd = Spring.GetActiveCommand()
			Spring.Echo(fmt('chkorderdbg click at %s,%s spot %d,%d active %s selected %d', tostring(sx), tostring(sy), wx, wz, tostring(acmd), #(Spring.GetSelectedUnits() or {})))
			orderJob.armed = true; orderJob.kept = false
			-- the end-game box (up since the game over, S 1500) takes every press inside x 0.14-0.86, y 0.1-0.8 of the view
			-- (CEndGameBox::MousePress, EndGameBox.cpp:97-109) - put away for the click (enabledMode 0 takes none, :100) and
			-- shown again at once; the GUI gives the command at its next Update, the box's state is nothing to it
			Spring.SendCommands('endgraph 0')
			debug.emulateMouseMove(math.floor(sx + 0.5), math.floor(sy + 0.5))
			debug.emulateMousePress(1); debug.emulateMouseRelease(1)
			Spring.SendCommands('endgraph 1')
			local bx, by, bz = Spring.GetUnitPosition(b)
			local cx, cy = Spring.WorldToScreenCoords(bx, by, bz)
			if cx and cy then debug.emulateMouseMove(math.floor(cx + 0.5), math.floor(cy + 0.5)) end
		end }
	end
	if f == 4000 and not GUI2_LEG then Spring.SelectUnitArray({}) end
	if f == 4000 and not GUI2_LEG and not HEADLESS_LEG and debug and debug.emulateMouseMove then
		Spring.SetActiveCommand(nil)   -- the build placement off before the selection is cleared
		local vsx, vsy = Spring.GetViewGeometry()
		if vsx and vsx > 0 then debug.emulateMouseMove(math.floor(vsx / 2), math.floor(vsy / 2)) end
	end
	-- N2-016 (7 Sep 2026): a drag-box selection through the real mouse path. LuaUI's
	-- debug.emulateMouseMove / Press / Release (rts/Lua/LuaDebugExtra.cpp, registered
	-- LuaUI.cpp:132) call CMouseHandler::MouseMove / MousePress / MouseRelease
	-- (MouseHandler.cpp:308-327), and the release with a drag longer than the
	-- threshold reaches CSelectedUnitsHandler::HandleUnitBoxSelection (:594 -> :288),
	-- the box code Spring.SelectUnitArray bypasses. At f=990, with the overhead camera
	-- put at f=961 above team 1's standing original army (22 units of defs 279, 307
	-- and 388 at x 7415-7630, z 3061-3244, velocity zero, on land at y about 67, present
	-- at S 960 and S 1020 of the 7 Sep 2026 baseline; the camera's ground point (7610,
	-- 3210) sits inside the cluster so units fall on both sides of the view's centre
	-- lines) and restored at f=991: two
	-- drags, each pressed at 55 % / 55 % of the view and released at a left corner (boxA
	-- to 5 % / 10 %, boxB to 5 % / 90 %), so one of the two left quadrants holds the
	-- cluster's left part whichever way the vertical screen axis maps to world z. NOT
	-- the exact centre pixel (measured, runs-v3/20260907-050454-baseline): a press whose
	-- ray is the camera's forward axis gives zero box coefficients, and the engine then
	-- keeps its default half-planes +up / -up and +right / -right (MouseHandler.cpp:
	-- 578-586), which are complementary, so that box can hold nothing. The press point
	-- decides the receiver: the world around the centre before the f=1200
	-- GameOver, while every edge and corner of the 800 x 600 view belongs to a BAR panel
	-- (measured: presses at 25 %/25 %, 70 %/65 %, 95 %/70 % and 95 %/85 % never reached
	-- the engine's box). BAR sets MouseDragSelectionThreshold to 8 on every view size
	-- (console 'Setting Mouse Drag thresholds'), so on the headless 8 x 8 view a drag
	-- from the centre cannot exceed it and both boxes read 'none' there by construction;
	-- the gui leg is the live companion. Each box is recorded as sorted ids, then the
	-- cursor is parked at the view centre (a cursor left at an edge scrolls the camera on
	-- the headless legs, whose config has no edge-move keys) and the selection that
	-- existed before the drags is put back, so the cross-leg 'sel' lines of the next
	-- checkpoint see nothing of it. All calls run inside this one callin, so no physical
	-- input can interleave. By f=990 team 0 has died (its units are dying, isDead set,
	-- and the local player is a spectator with full select - measured in the 7 Sep 2026
	-- diagnostics), so every team's live units are candidates (SelectedUnitsHandler.cpp:
	-- 296-307 CanISelectTeam); team 1 is alive until the f=1250 kill. Two earlier
	-- placements caught nothing although the engine built the intended box (measured
	-- with a diagnostic build and Spring.GetSelectionBox): the bots both sides spawn at
	-- f=960 stand in water (y about -74 / -88) and are dead by f=990 (Spring.GetUnitIsDead
	-- true; AddUnit :397-401 refuses them). The 'boxArect' /
	-- 'boxBrect' lines are the ground points under the press and release pixels and the
	-- 'boxAunits' / 'boxBunits' lines the units inside that ground rectangle (raw API
	-- results, the synthetic surrogate beside the real path). The standing selection at
	-- f=990 is the one of f=960, empty. The boxes get their own
	-- per-leg block '#B GUIPERLEG 990' (flushed with the f=1020 checkpoint), and the
	-- camera window 961-991 lies between the f=960 and f=1000 camera content: with the
	-- temporary camera in place at f=960 the centre-row picks over the cluster flipped
	-- between feature ids run to run (measured, runs-v3/20260907-044957-baseline vs
	-- 045215-check), the draw-timed icon state the idea record warns about.
	-- WHY f=960 AND NOT THE LATE CORNER (measured 7 Sep 2026): at f=4560 three press
	-- points (25 %/25 %, 70 %/65 %, 95 %/70 %) left the selection untouched; a
	-- diagnostic build logging the gates of CMouseHandler::MouseRelease showed the
	-- active receiver set to the static Lua input receiver (button held, drag 758 px,
	-- no draw mode, no fps mode, not chorded, engine box enabled, RmlUi idle): a LuaUI
	-- widget had taken the press (MouseHandler.cpp:375-377), and the release went to it
	-- (:534). From the f=1200 GameOver BAR keeps its awards overlay up, so every later
	-- press belongs to LuaUI; before it the world takes the press.
	-- (the drag itself: runBox, on the draw path - see the draw-path note above widget:GameFrame)
	-- R1-072 (7 Sep 2026): the window is minimised at f=1500 (Spring.SetWindowMinimized
	-- -> SDL_MinimizeWindow, GlobalRendering.cpp:1829-1844; SDL_WINDOWEVENT_MINIMIZED ->
	-- SpringApp.cpp:1150 globalRendering->active = false, draws skipped) and restored by
	-- the wrapper when it sees the console marker below (SW_SHOWNOACTIVATE, wall-clock),
	-- which raises SDL_WINDOWEVENT_RESTORED -> active = true. Every record must be the
	-- same as without it; the marker itself lands as one 'Console' line of the per-leg
	-- EVPERLEG block. Headless legs have no window: the call returns false and nothing
	-- happens. Post-load only (P3-13: hidden DURING LOAD never recovers).
	if f == 1500 then Spring.Echo('chkora:minimize'); Spring.SetWindowMinimized() end
	-- R1-031 (7 Sep 2026): a creg savegame at f=4260, on every leg ('save' is an unsynced
	-- action, UnsyncedGameCommands.cpp:3751 SaveActionExecutor -> CGame::Save queues it and
	-- SpringApp's main loop writes Saves/chk.ssf after this frame, SpringApp.cpp:923). The
	-- wrapper's 'sv' leg loads h1's copy and runs f=4261-4800 on h1's configuration; the
	-- creg save carries the synced Lua state (CregLoadSaveHandler.cpp:228-242), so the late
	-- corner phases run there from the same state. The file is one 'entry Saves/chk.ssf' line
	-- of every leg's footprint block.
	-- WHY f=4260 (BASE-300) AND NOT BASE-60 (measured 7 Sep 2026): the engine draws a new wind
	-- direction from the synced RNG every 451 frames (Wind.cpp: windDirTimer cycles over
	-- WIND_UPDATE_RATE+1, the draw runs after the Lua GameFrame call), so a draw falls near f=4511.
	-- The 'w' line (wind) shows a diverged loaded game only if that draw comes well after the
	-- save: with the save at 4500 the R1-031 build's sv leg had 'w' identical to the control
	-- (runs-v3/20260907-184653-check, the draw 11 frames after the load); with the save 250
	-- frames before the draw its 'w' moved at the next checkpoint (runs-v3/20260907-165158-check,
	-- save 4260, END 4560). END stays a multiple of 600 so the window also holds a 'fori' checkpoint.
	if f == 4260 then Spring.SendCommands('save chk') end
	-- Lifecycle backstop, not a verdict. The gadget owns quitforce; if it fails to
	-- load, the game runs forever and the failure surfaces only as a wrapper
	-- timeout (measured: a syntax error in the gadget cost a 10-minute stall).
	-- The wrapper still decides PASS/FAIL - this only makes the failure fast.
	-- 24 Sep 2026: the margin was 30 frames and that was a wall-clock dependence: the base engine honours a
	-- Spring.Reload only at the top of its main loop, after ClientReadNet has simulated every frame buffered so far,
	-- so after a suspension the first game legitimately overshoots END by the buffered frames (measured: h4 ran
	-- 4801-4837 after its reload request at 4800; runs-v3/20260924-075447-check, the tenth paused check). At +30
	-- this backstop then quit the leg instead of letting it reload, and the second game never ran. A burst is
	-- bounded by the local server's lead (30 frames) plus its catch-up (30 more); 600 frames sits far beyond it
	-- and still ends a leg whose gadget never quits within a second of sim time at speed 20.
	-- (5 Oct 2026: never on the pair host, which runs on until its clients have left - its own fail-safes are wall-clock)
	if not PAIR_HOST and f > math.max(END_FRAME, QUIT_FRAME) + 600 then Spring.SendCommands('quitforce') end
	-- FW-W7 (2 Sep 2026): exercise the unsynced main-thread quadfield walkers -
	-- the GetVisible*/ScreenRect route the U-block's synced dedup family never
	-- reaches (measured: a build crashing inside GetVisibleUnits ran the full
	-- content untouched, 1653 blocks identical). Results are DISCARDED: draw-side
	-- VALUES failed the stability gate (see projectDraw), but the CALLS are
	-- content - a torn iteration / UAF on this route kills the process, and the
	-- wrapper's exit-code and stream-completeness arms carry the verdict
	-- externally. Gated past f=600 like the broken-build guard convention.
	if f > 600 then
		if Spring.GetVisibleUnits then Spring.GetVisibleUnits() end
		if Spring.GetVisibleFeatures then Spring.GetVisibleFeatures() end
		if Spring.GetVisibleProjectiles then Spring.GetVisibleProjectiles() end   -- B9 / C2-UNWRAPPED (24 Sep 2026): the projectile walker too
		if Spring.GetUnitsInScreenRectangle then Spring.GetUnitsInScreenRectangle(0, 0, 4096, 4096) end
	end
	-- R1-001 (5 Sep 2026): the per-frame dead-id readers past f=600, the FW-W7
	-- pattern: results DISCARDED, the calls are content. GetSelectedUnitsSorted /
	-- Counts resolve every selected id with no null check (LuaUnsyncedRead.cpp:
	-- 441/461); GetDefaultCommand and GetCurrentTooltip resolve the leader
	-- (SelectedUnitsHandler.cpp:884/969). A unit that dies while selected leaves the
	-- selection inside the kill on the base engine (BAR's unit_dead.lua:18 ->
	-- SetUnitNoSelect -> LuaUnsyncedCtrl.cpp:2313 RemoveUnit) or at deletion
	-- (DependentDied, SelectedUnitsHandler.cpp:728); a build that loses both keeps
	-- the freed id, and an access violation inside these reads is turned by the
	-- engine into a failed GameFrame callin that removes this view - the wrapper's
	-- short-output arm carries it, the exit-code arm carries the engine's own cursor
	-- reader (SetCursorIcon -> GetDefaultCmd from CGame::UpdateUnsynced, every leg).
	if f > 600 then
		Spring.GetSelectedUnits()
		Spring.GetSelectedUnitsSorted()
		Spring.GetSelectedUnitsCounts()
		Spring.GetDefaultCommand()
		Spring.GetCurrentTooltip()
	end
	end   -- not PL_LEG
	if f % CHECK_EVERY == 0 and f <= (GUI2_LEG and 360 or PL_LEG and 300 or END_FRAME) then   -- gui2 (25 Sep 2026, B18): records stop at 360, see the gadget's note; gui3 (5 Oct 2026) at 240, below its plq0 hold (REC_LAST)
		if GUI2_LEG and f == 240 then
			-- B28: the held-frame save, written by the main loop long before this checkpoint (the hold ended at ~f=130)
			-- presence only: the save's SIZE differed between two runs of the same frame (13543543 in the pinned run of
			-- 24 Sep 2026 21:55, another in its check) - the creg stream carries content that is not a record
			rec(fmt('holdsave exists=%s', tostring(VFS.FileExists('Saves/chkhold.ssf', VFS.RAW))))
		end
		if GUI2_LEG then
			k17window(f)
		end
		out(fmt('#B EV %d', f))
		for i = 1, en do out(ev[i]) end
		ev, en = {}, 0
		out(fmt('#B EVNET %d', f))
		sort(nv)                      -- order-normalised; content and count preserved
		for i = 1, nn do out(nv[i]) end
		nv, nn = {}, 0
		if GUI2_LEG then
			out(fmt('#B K08PERLEG %d', f))   -- K08 / B1: the window's GameFrame deliveries, one raw line each (see k08buf)
			for i = 1, k08n do out(k08buf[i]) end
			k08buf, k08n = {}, 0
		end
		-- NOT flushed per checkpoint: see recp(). Accumulated to one end-of-run block.
		project(f)
		if f % 240 == 0 then projectDeep(f); projectDraw(f) end
		flush()
	end
end

-- Timing checks (30 Sep 2026; review rows 76 'rt behind', 80 'light-draws-per-frame', 81 'heavy-max-frames-per-draw';
-- the operator's ruling of 30 Sep 2026: the run writes each draw raw, the wrapper applies each check's own rule with its
-- own tolerance): ONE raw line per DrawWorld on gui2 (frames <= 100) and gui3 (frames <= 360) - 'draw <draw frame>
-- <game frame> <offset> <paused> <selected units> <wanted speed> <wall ms>' - appended to chk_draws.txt, which the
-- wrapper keeps beside the run (never digested) and reduces to '<tag>-draws.txt' (chk3-run.ps1 Write-DrawsStream):
-- gui3: no unpaused draw's offset below zero (rt behind: Game.cpp:1265-1335, every branch of the base's
-- interpolation offset is >= 0) and some sim frame at speed 1 drawn twice or more (light-draws: a draw needs no new
-- sim frame, Game.cpp:1258); gui2: the frame gaps between draws with every unit selected (57-92) against the same
-- stretch without a selection (20-55) (heavy-max: a draw that waits on the sim while units are selected shows as sim
-- frames passing between draws). Nothing in the run decides: raw values only.
local DRAWS_LEG = GUI2_LEG or PL_LEG
local drawsBuf, drawsN, drawsT0 = {}, 0, Spring.GetTimer()
local function drawsFlush()
	if drawsN == 0 then return end
	pcall(function()
		local fh = io.open('chk_draws.txt', 'a')
		fh:write(concat(drawsBuf, '\n', 1, drawsN)); fh:write('\n'); fh:close()
	end)
	drawsBuf, drawsN = {}, 0
end
local function drawsLine()
	local f = Spring.GetGameFrame() or -1
	if f > (GUI2_LEG and 100 or 360) then return end
	local speed, _, paused = Spring.GetGameSpeed()
	local lo, hi = Spring.GetDrawFrame()
	drawsN = drawsN + 1
	drawsBuf[drawsN] = fmt('draw %d %d %s %d %d %s %s', (lo or 0) + 65536 * (hi or 0), f, g(Spring.GetFrameTimeOffset() or 0),
		paused and 1 or 0, Spring.GetSelectedUnitsCount() or 0, g(speed or 0), g(Spring.DiffTimers(Spring.GetTimer(), drawsT0) * 1000))
	if drawsN >= 200 then drawsFlush() end
end
-- G7: LuaUI draw-context read storm.  Exercised, never recorded - which sim frame
-- a draw observes is wall-clock dependent by design.
function widget:DrawWorld()
	if DRAWS_LEG then drawsLine() end
	if GUI2_LEG then k17read('DrawWorld') end
	local us = Spring.GetAllUnits()
	for i = 1, math.min(#us, 50) do
		Spring.GetUnitPosition(us[i])
		Spring.GetUnitHealth(us[i])
	end
end
-- B1 / K08 (gui2): the draw's boundaries (DrawGenesis is the first draw callin of CGame::Draw, DrawScreenPost the last)
function widget:DrawGenesis()
	if not GUI2_LEG then return end
	k08drawing = true
end
function widget:DrawScreen()
	if GUI2_LEG then k17read('DrawScreen') end
	if GUI2_LEG then c2texDraw() end   -- review row 61: the plate hold's flat ground, once per hold
end
-- B4 / K18 (25 Sep 2026, the gui and gui2 legs): the draw number as a strip of 32 bit-blocks (12 x 24 px, x 240-623,
-- rows 536-560 from the top of the 600-row view), white for a set bit, and a second copy on rows 568-592 so the
-- wrapper's sampler drops a torn read (the two copies disagreeing) instead of counting it. Drawn after every widget's
-- DrawScreen (this callin); outside every measured region of the captures (gui2's player list starts at x 650, its
-- 'Battle Paused' lines end above row 500, the end-game box ends at row 480; the gui leg loads no stock widget; the
-- player leg's measured regions are its grid menu cell, left of x 224, and rows 100-449). 30 Sep 2026 (review row 35):
-- the number is the engine's own draw frame (Spring.GetDrawFrame, globalRendering->drawFrame: 16 bits each return)
-- instead of a count this file kept, and the player leg draws the strip too (sampled with gui2, gui4 until its leg goes).
-- The first form stood on rows 8-64 under the game's console text: MEASURED 743 torn reads of 3200 (the capture
-- markers echo there). The wrapper samples the windows as fast as PrintWindow returns and records only backward
-- steps of the counter, with a floor on the sample count of the check (chk3-run.ps1, Start-K18Sampler).
local K18_LEG = GUI2_LEG or PL_LEG or not (HEADLESS_LEG or CLIENT_LEG)   -- 30 Sep 2026: gui3 too (gui4 went the same day)
local function k18strip()
	local vsx, vsy = Spring.GetViewGeometry()
	if not (vsx and vsy and vsy >= 592) then return end
	local lo, hi = Spring.GetDrawFrame()
	local v = (lo or 0) + 65536 * (hi or 0)
	for i = 0, 31 do
		local bit = v % 2; v = (v - bit) / 2
		gl.Color(bit, bit, bit, 1)
		gl.Rect(240 + 12 * i, vsy - 560, 252 + 12 * i, vsy - 536)
		gl.Rect(240 + 12 * i, vsy - 592, 252 + 12 * i, vsy - 568)
	end
	gl.Color(1, 1, 1, 1)
end
function widget:DrawScreenPost()
	if K18_LEG then k18strip() end
	if not GUI2_LEG then return end
	k08drawing, k08updSeen = false, false
end

function widget:Initialize()
	-- The AI half of the C2 finding (26 Sep 2026): in the second game the player is a spectator (chk3-run.ps1, the second
	-- script: the reading AI ChkAI holds team 0 alone) - full view and full select OFF from the load, so this handle's read
	-- access (CLuaUI SetFullRead(gu->spectatingFullView)), the LOS every unsynced record sees and the selection rights are
	-- team 0's, as the player's were in the first game; 'specfullview' is executed locally at once (UnsyncedGameCommands.cpp)
	if SECOND_GAME and not GUI2_LEG and not CLIENT_LEG then Spring.SendCommands('specfullview 0') end
	widgetHandler:RegisterGlobal(widget, 'chkora_xcall', chkora_xcall)
	widgetHandler:RegisterGlobal(widget, 'chkora_cap', chkora_cap)
	widgetHandler:RegisterGlobal(widget, 'chkora_cam9r', chkora_cam9r)   -- B22
	widgetHandler:RegisterGlobal(widget, 'chkora_roster', chkora_roster)   -- review row 17
	widgetHandler:RegisterGlobal(widget, 'chkora_camc2', chkora_camc2)   -- B11 / C2-VIEW
	widgetHandler:RegisterGlobal(widget, 'chkora_c2tex', chkora_c2tex)   -- review row 61
	if GUI2_LEG then widgetHandler:RegisterGlobal(widget, 'chkora_c2settled', chkora_c2settled) end   -- 5 Oct 2026: the c2 markers' camera gate
	if PL_LEG then widgetHandler:RegisterGlobal(widget, 'chkora_plPending', chkora_plPending) end   -- 5 Oct 2026: gui3's quit gate
	-- /luaui reload at f=1400 re-enters here; the file is opened in append mode so
	-- everything written before the reload survives.  W6's "reloaded UI silently
	-- deaf" shows up as the event stream going quiet after this point.
	recn('WidgetInit')
end

function widget:Shutdown()
	if DRAWS_LEG then drawsFlush() end   -- the timing checks' raw draws (see drawsLine)
	-- One aggregated per-leg block. These deliveries' BLOCK PLACEMENT is wall-clock
	-- dependent even within a single leg run-to-run (measured: GamePaused landed in
	-- '#B EVPERLEG 540' on one run and elsewhere on the next), so comparing them per
	-- checkpoint could never be stable. Aggregating removes the timing axis while
	-- keeping content and count - a doubled GamePaused is still two lines.
	out('#B EVPERLEG all')
	sort(pv)
	for i = 1, pn do out(pv[i]) end
	pv, pn = {}, 0
	widgetHandler:DeregisterGlobal(widget, 'chkora_xcall')
	widgetHandler:DeregisterGlobal(widget, 'chkora_cap')
	widgetHandler:DeregisterGlobal(widget, 'chkora_roster')
	widgetHandler:DeregisterGlobal(widget, 'chkora_cam9r')
	widgetHandler:DeregisterGlobal(widget, 'chkora_camc2')
	widgetHandler:DeregisterGlobal(widget, 'chkora_c2tex')
	if GUI2_LEG then widgetHandler:DeregisterGlobal(widget, 'chkora_c2settled') end
	if PL_LEG then widgetHandler:DeregisterGlobal(widget, 'chkora_plPending') end
	out('#B UISHUTDOWN 0')
	out('uishutdown')   -- frameless: the quit frame is net-timed (1800 vs 1850 gui)
	flush()
end
