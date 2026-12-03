/* BAR-Checker: the reading AI (ChkAI), 26 Sep 2026 - the AI half of the C2 finding ("an AI that reads selection or groups
 * through the AI callback"). The engine's NullAI source (AI/Skirmish/NullAI/src/AIExport.c) with ONE addition: at fixed
 * frames the AI reads the local player's selection and the groups through the C callback (getSelectedUnits, Unit_getGroup,
 * getGroups) and logs one line through Log_log, which the console carries and the checker's widget records (a 'chkora:'
 * line of its aggregated per-leg block '#B EVPERLEG all': sorted, content and count, no delivery frame - the engine pushes
 * console lines to Lua from its unsynced Update, Game.cpp:1396, on no fixed frame). Everything else is NullAI's: it gives
 * no orders and changes nothing.
 *
 * WHERE IT RUNS. Alone on team 0 of the SECOND in-process game (h1, h4, h32 and gui reload into it at 4800; the pair's
 * host hc never starts it, chk3_oracle.lua onEnd),
 * from that game's start script: the wrapper adds '[AI2] { ShortName = ChkAI; ... Team = 0; }' beside the two NullAI
 * sections and makes the player a SPECTATOR viewing team 0 (chk3-run.ps1, the second script; the widget switches full
 * view and full select off at its load there), so the AI exists from frame 0 like the NullAIs, nothing about it is
 * net-timed, and the callback's condition holds (AICallback.cpp:1710: the local ally team is team 0's). The pairing of a
 * human player with an AI on the same team is not viable on this engine and game: a runtime attach ('aicontrol') lands on
 * a net-timed frame and the engine crashed at that team's death (EOH::DestroySkirmishAI twice, the fault
 * chk3_oracle.lua's aikill comment guards against; the gui and h1 legs at 990 of the first game on 26 Sep 2026, the AI
 * attached at 603), and a script AI on the player's team never let the second game start (BAR's spawn gadget readies no
 * player on an AI team, game_initial_spawn.lua:457; the gui leg stood at the load). In the second game team 0 lives to the
 * end with some 300 units. The reads run only in the fixed window below, inside the second game's compared range (its
 * records are cut at 660) and after the frames the checker's group churn needs to be under way (from 120). The AI's update event runs at the
 * start of the sim frame, before the Lua GameFrame callins (Game.cpp SimFrame: eoh->Update() before
 * eventHandler.GameFrame), so a read at frame F sees the selection and the groups as the churn left them at its tick F-10
 * (chk3_oracle.lua: a 24-unit slice of team 0 selected and its first twelve units grouped every 10 frames, gid =
 * floor(f/10) % 3, four slices rotating over the first 60 units) - a different slice at every read and a group per unit
 * that cycles every 40 frames, which is what the two AI broken builds need (AI-selection-read-served-from-a-stale-copy,
 * AI-group-read-served-from-the-first-read). Measured 26 Sep 2026 (the first game, before the crash): ten reads, 3 to 13
 * selected, groups 0/1/2 cycling.
 *
 * The line: 'chkora:ai f=<frame> sel=<n> <id>:g<group> ... groups=<count>' - the selected ids sorted, the first eight with
 * their groups (-1 = none), then the count of the local player's groups.
 *
 * 30 Sep 2026 (review row 97, getGroups): the count was 10 at every read (the ten hot-key groups; only an AI can add a
 * group, CAICallback::CreateGroup), so a count answered from a copy could never show. At the read frames 380 and 560 the
 * AI creates one group of its own (COMMAND_GROUP_CREATE, the team's group handler, before that frame's read): the count
 * reads 10 at 300-360 and 11 from 380 on (MEASURED runs-v3/20260930-181104-baseline; the group holds nothing, so the
 * handler's next Update frees its id - CGroup::RemoveIfEmptySpecialGroup - and the creation at 560 reuses the freed
 * slot, CGroupHandler::CreateNewGroup, while getGroups counts the groups vector's size: 11), and a stale copy reads 10
 * throughout. The AI still gives no orders to any unit; the groups it creates hold nothing. */
#include "AIExport.h"
#include "ExternalAI/Interface/AISEvents.h"
#include "ExternalAI/Interface/SSkirmishAICallback.h"
#include "ExternalAI/Interface/AISCommands.h"
#include <stdio.h>
#include <stdlib.h>

/* the read window: every CHK_STEP frames from CHK_FIRST to CHK_LAST inclusive (300, 320, ..., 640: eighteen reads) */
#define CHK_FIRST 300
#define CHK_LAST  640
#define CHK_STEP  20

static const struct SSkirmishAICallback* chkCallback = 0;

static int chkCompareInts(const void* a, const void* b) {
	const int x = *(const int*)a; const int y = *(const int*)b;
	return (x > y) - (x < y);
}

EXPORT(int) handleEvent(int skirmishAIId, int topic, const void* data) {
	if (topic == EVENT_INIT) {
		const struct SInitEvent* e = (const struct SInitEvent*)data;
		chkCallback = e->callback;   /* nothing logged at init or release: no line outside the window */
		return 0;
	}
	if (topic == EVENT_RELEASE) {
		chkCallback = 0;
		return 0;
	}
	if (topic == EVENT_UPDATE && chkCallback) {
		const struct SUpdateEvent* e = (const struct SUpdateEvent*)data;
		if (e->frame == 380 || e->frame == 560) {
			struct SCreateGroupCommand cmd;
			cmd.ret_groupId = -1;
			chkCallback->Engine_handleCommand(skirmishAIId, COMMAND_TO_ID_ENGINE, -1, COMMAND_GROUP_CREATE, &cmd);
		}
		if (e->frame >= CHK_FIRST && e->frame <= CHK_LAST && ((e->frame - CHK_FIRST) % CHK_STEP) == 0) {
			int ids[64];
			int n = chkCallback->getSelectedUnits(skirmishAIId, ids, 64);
			int gids[16];
			int g;
			char buf[1024];
			int len, i;
			if (n < 0) n = 0;
			if (n > 64) n = 64;
			qsort(ids, (size_t)n, sizeof(int), chkCompareInts);
			len = snprintf(buf, sizeof(buf), "chkora:ai f=%d sel=%d", e->frame, n);
			for (i = 0; i < n && i < 8 && len < 900; ++i)
				len += snprintf(buf + len, sizeof(buf) - len, " %d:g%d", ids[i], chkCallback->Unit_getGroup(skirmishAIId, ids[i]));
			g = chkCallback->getGroups(skirmishAIId, gids, 16);
			len += snprintf(buf + len, sizeof(buf) - len, " groups=%d", g);
			chkCallback->Log_log(skirmishAIId, buf);
		}
	}
	return 0;
}
