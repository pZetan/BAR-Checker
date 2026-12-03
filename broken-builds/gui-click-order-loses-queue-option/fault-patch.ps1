# Review row 84 (30 Sep 2026): the third input of F3, a shift-queued order. The base gives an order the GUI issues for a
# click its queue option when the queue key is on (CGuiHandler::CreateOptions, GuiHandler.cpp:1633-1654: InvertQueueKey = 1
# turns the key on without Shift, GuiHandler.cpp:101-102) unless a mouse button is still held (the 'rocker' gesture); the
# click's own button is released before the order is made (MouseHandler.cpp:521, pressed = false, then the receiver's
# MouseRelease). THIS BUILD, past frame 3000, counts the left button of the click that issued the order as still held, so a
# left-click order under the queue key loses its queue option: the player's queued order replaces the queue instead of
# appending to it. The gui leg's placement click at 3800 (chk3_oracle_ui.lua, the order job: the shift builder selected, its
# dragon's-teeth option active) carries it: 'order <cmd> <x> <z> shift=true' on the base, shift=false here.
@{
name = 'gui-click-order-loses-queue-option'
file = 'rts\Game\UI\GuiHandler.cpp'
target = 'spring'
expectedExit = 1
expectedKinds = @('order')   # MEASURED 30 Sep 2026 (check): runs-v3/20260930-131505-check FAIL, gui '#B GUIPERLEG order' 'order -84 00401946 0080af45 shift=false' against shift=true; kinds order=2 alone
cluster = 'Shift-queued orders: a click-issued order under the queue key loses its queue option'
collector = "the gui leg's '#B GUIPERLEG order' block, 'order <cmd> <x> <z> shift=<bool>' (the command kept at CommandNotify)"
find = @('		if (!invertQueueKey ||
		    (!mouse->buttons[SDL_BUTTON_LEFT].pressed &&
		     !mouse->buttons[SDL_BUTTON_RIGHT].pressed)) {
')
repl = @('		// ONE FAULT (review row 84, 30 Sep 2026): past frame 3000 the left button of the click that issued the order counts
		// as still held, so the rocker test drops the queue option of every left-click order
		const bool leftHeld = mouse->buttons[SDL_BUTTON_LEFT].pressed || (!rightMouseButton && gs->frameNum >= 3000);
		if (!invertQueueKey ||
		    (!leftHeld &&
		     !mouse->buttons[SDL_BUTTON_RIGHT].pressed)) {
')
}
