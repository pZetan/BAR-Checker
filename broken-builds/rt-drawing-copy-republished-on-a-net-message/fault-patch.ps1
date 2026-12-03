# rt (25 Sep 2026), "new 66.txt" comment 6, item 4: "In multiplayer, health bars and icons freeze, then jump, while GL4
# models keep moving - any network message between frames republishes the drawing copy with no movement in it". The
# base saves every object's previous transform only at the start of a sim frame (CGame::SimFrame ->
# CUnitHandler::UpdatePreFrame), so between two sim frames the draw interpolates from that saved transform to the
# current position as its offset advances. THIS BUILD, past frame 900, saves the previous transform again for every
# processed network packet (CGame::ClientReadNet, NetCommands.cpp, right after a packet is taken from the queue), so a
# message between frames sets previous = current and the drawn position stops moving until the next sim frame. The rt
# leg sends one LuaUI message per draw from frame 900 (the widget's rtDraw), so every draw meets a fresh packet; the
# 'rt freeze' set (probes whose view x did not change between two draws of the same frame while the offset advanced)
# carries it.
@{
name = 'rt-drawing-copy-republished-on-a-net-message'
file = 'rts\Net\NetCommands.cpp'
target = 'spring'
expectedExit = 1
# 1 Oct 2026: re-measured on gui2 after gui4's drop (e7135c23) - the record is the hold's capture class 'view' (MEASURED -Mode check -GuiExe spring-broken.exe, runs-v3/20261001-061356-check: gui2 FAIL - block 'cap|#B CAPPERLEG endgraph' differs [2 differ] kinds: cap[mm=2 mmblob=2 mmicon=2 view=2]: 'view c2freeze at A' -> 'at C' (the endpoint, after the message held before the marker); c2back (no message while held) unchanged; the endgraph minimap counts 66 -> 63 a knock-on, exit 1). 'rt' was gui4's set.
expectedKinds = @('view')
# MEASURED 25 Sep 2026 against the rt-b4 pin: rt FAIL from '#B EV 1200', kinds chk_results_ui[rt=4] - 'rt freeze' full at EV 1200
# and EV 1440 against 'none'; OVERALL FAIL 187.5 s wall.
cluster = 'rt / comment 6 item 4: a network message between frames republishes the drawing copy with no movement in it'
collector = "the rt leg's 'rt freeze' set at EV 1200 and EV 1440 (one LuaUI message per draw from 900)"
find = @('		const uint8_t* inbuf = packet->data;
		const uint32_t dataLength = packet->length;
		const uint8_t packetCode = inbuf[0];
')
repl = @('		const uint8_t* inbuf = packet->data;
		const uint32_t dataLength = packet->length;
		const uint8_t packetCode = inbuf[0];
		// ONE FAULT (rt, 25 Sep 2026): past frame 900 every processed packet saves the previous transforms again
		if (gs->frameNum > 900)
			unitHandler.UpdatePreFrame();
')
}
