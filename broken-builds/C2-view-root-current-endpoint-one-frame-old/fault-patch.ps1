# B11 / C2-VIEW (25 Sep 2026): "Root transforms versus piece transforms ... refer to different views". The base uploads
# a root transform pair per object - the previous frame's (preFrameTra) and the current (ModelDrawerData.h:172-177) -
# and a pair per piece, and the model shader interpolates both pairs by one offset (ModelVertProgGL4.glsl:312-314,
# 342-344). THIS BUILD writes the previous frame's transform into the CURRENT root endpoint as well: the root is drawn
# one frame behind while the pieces are current. The checker's 'c2root' scene (a bot whose root and root piece move by
# opposite offsets every frame, stationary on the base at every interpolation) then draws half a step off its anchor.
@{
name = 'C2-view-root-current-endpoint-one-frame-old'
file = 'rts\Rendering\Common\ModelDrawerData.h'
target = 'spring'
expectedExit = 1
expectedKinds = @('view')   # MEASURED: to fill (gui2 'view c2root at ...'; the 9q hold's own view record moves too)
cluster = 'C2-VIEW: the current root endpoint one frame old, the pieces current - a model drawn from two views'
collector = "gui2's 'c2root' capture ('view c2root at ...') and the 9q hold's view record"
find = @('	stma.UpdateIfChanged(0, tmPrev);
	stma.UpdateIfChanged(1, tmCurr);
')
repl = @('	stma.UpdateIfChanged(0, tmPrev);
	// ONE FAULT (B11 / C2-VIEW, 25 Sep 2026): the current root endpoint written from the previous frame''s transform
	stma.UpdateIfChanged(1, tmPrev);
')
}
