# Review row 61 (30 Sep 2026, second form): the stock Ground AO plate drawn with its moving model. BAR's plate (LuaUI
# gui_ground_ao_plates_gl4.lua, a DrawPrimitiveAtUnit instance) is positioned by its shader from the engine's transforms
# buffer: the lerp of the unit's previous and current synced transforms by the draw offset (DrawPrimitiveAtUnit.vert.glsl:81,
# LuaShader.lua GetModelWorldTransform) at the base index the Lua instance query handed it (LuaVBOImpl.cpp
# InstanceDataFromGetData: transformsUploader.GetElemOffset(unit), the unit's own pair; the pairs are written by
# ModelDrawerData.h:172-195 - [0] previous, [1] current, then one pair per piece). The model's own draw reads the same
# pair (3DModelVAO.cpp:293), so plate and model move together on the base. THIS BUILD hands the Lua instance query the
# pair past the unit's own - the first piece's model-space pair - from frame 300 on (the checker's plate unit is created
# at 362): the plate is drawn where that pair puts it, at the map's origin, apart from its model, which the engine's own
# path still draws in place. (The first form faulted TransformsUploader::GetElemOffset(const CUnit*) itself and moved
# the model as well: runs-v3/20260930-200752-check, 'view' moved, the plate line did not.)
# The checker's plate scene on gui2 ('c2plate', the hold at 420, straight down over a flat (0, 0, 0.5) ground, the
# armllt's near-black plate core round its footprint: 'plate c2plate at A' on the base) carries it; the other DrawPrimitiveAtUnit
# instances (the stock selection circle, icons) leave their units the same way.
@{
name = 'lua-instance-transform-slot-past-the-unit'
file = 'rts\Lua\LuaVBOImpl.cpp'
target = 'spring'
expectedExit = 1
expectedKinds = @('plate')   # MEASURED 30 Sep 2026, runs-v3/20260930-230506-check: gui2 cap 'plate c2plate at none' (base A) - and 'view' at every c2 hold beside it: BAR's CUS gadget draws the models through the same Lua instance query, so they move with the plate
cluster = 'The stock Ground AO plate apart from its model: the transform pair handed to a Lua instance is past the unit''s own'
collector = "gui2's 'plate c2plate at <labels>' line (base A)"
find = @('#include "Sim/Misc/LosHandler.h"
', '	const TObj* obj = LuaUtils::SolIdToObject<TObj>(id, __func__);
	const uint32_t traOffset = static_cast<uint32_t>(transformsUploader.GetElemOffset(obj));
')
repl = @('#include "Sim/Misc/LosHandler.h"
#include "Sim/Misc/GlobalSynced.h"   // chk broken build: gs->frameNum
', '	const TObj* obj = LuaUtils::SolIdToObject<TObj>(id, __func__);
	uint32_t traOffset = static_cast<uint32_t>(transformsUploader.GetElemOffset(obj));
	// ONE FAULT (review row 61, 30 Sep 2026): past frame 300 the pair handed to a Lua instance is the one past the object''s
	// own - its first piece''s (the engine''s own model draw, 3DModelVAO.cpp, keeps the right pair)
	if (gs->frameNum > 300 && traOffset != ~0u)
		traOffset += 2;
')
}
