# Review row 61 (1 Oct 2026, third form; the operator's ruling 25 of the same day): the stock Ground AO plate drawn with its
# moving model - a fault of the PLATE'S OWN draw path, which leaves the model where it is. The engine hands the plate and the
# model the same data (LuaVBOImpl.cpp InstanceDataFromGetData: the unit's transform pair at its base index; the pair itself
# from ModelDrawerData.h; timeInfo.w from UniformConstants.cpp:221), and both shaders lerp the same pair
# (DrawPrimitiveAtUnit.vert.glsl:81 via LuaShader.lua GetModelWorldTransform; cus_gl4.vert.glsl:585-586), so no fault in
# the data can part them - the second form (lua-instance-transform-slot-past-the-unit) moved the model with the plate for
# that reason. Where the two paths differ is the DRAW: BAR's plate (gui_ground_ao_plates_gl4.lua:89, the DrawPrimitiveAtUnit
# instance table) is a non-instanced DrawArrays of GL_POINTS over its instance table bound as the VERTEX stream, one point per
# unit, the unit's instance data at attribute location 5 (DrawPrimitiveAtUnit.lua:125 'instData'); the model is BAR's CUS
# gadget, an instanced DrawElements of the mesh (cus_gl4.lua, instData at location 6 on the instance stream). THIS BUILD,
# past frame 300, re-points attribute 5 of a non-instanced GL_POINTS draw to the NEXT element of the vertex stream
# (LuaVAOImpl.cpp DrawArrays: glVertexAttribIPointer at pointer + elemSizeInBytes), so every point - every plate - is drawn
# with the following unit's transform while its own size and colour attributes stay: the plate under the checker's armllt
# ('c2plate', A) takes the mex's transform 200 elmos east, and the model, drawn by the other path, stays at A.
# The checker's plate scene on gui2 ('c2plate', the hold at 420, straight down over a flat (0, 0, 0.5) ground, the armllt's
# near-black plate core round its footprint: 'plate c2plate at A' on the base) carries it.
@{
name = 'lua-points-vertex-attribute-one-element-ahead'
file = 'rts\Lua\LuaVAOImpl.cpp'
target = 'spring'
expectedExit = 1
expectedKinds = @('plate')   # MEASURED 1 Oct 2026, -Mode check -GuiExe spring-broken.exe, runs-v3/20261001-151922-check: "gui2: FAIL - block 'cap|#B CAPPERLEG c2plate' differs [1 differ, 0 missing, 0 extra of 118; by stream: cap=1] kinds: cap[plate=2]" - 'plate c2plate at A size 2048' against the base's 'size 512' (another unit's 2999-px plate at A; the class alone passed, runs-v3/20261001-132736-check), exit 1
cluster = 'The stock Ground AO plate apart from its model: the plate''s own point-draw path reads the next unit''s instance data'
collector = "gui2's 'plate c2plate at <labels>' line (base A)"
find = @('#include "LuaUtils.h"
', '	const auto result = DrawCheck(mode, inputs, false);

	vao->Bind();

	if (result.instCount == 0)
		glDrawArrays(mode, result.baseIndex, result.drawCount);
')
repl = @('#include "LuaUtils.h"
#include "Sim/Misc/GlobalSynced.h"   // chk broken build: gs->frameNum
', '	const auto result = DrawCheck(mode, inputs, false);

	vao->Bind();

	// ONE FAULT (review row 61, 1 Oct 2026): past frame 300 a non-instanced GL_POINTS draw reads its integer attribute 5 (the
	// instance data of a DrawPrimitiveAtUnit point: the unit''s transform slot) one element ahead - the plate of every unit is
	// drawn where the next unit stands; the model''s own instanced DrawElements path is untouched
	if (mode == GL_POINTS && result.instCount == 0 && vertLuaVBO && gs->frameNum > 300) {
		for (const auto& va : vertLuaVBO->bufferAttribDefsVec) {
			if (va.first != 5) continue;
			const auto& attr = va.second;
			if (attr.type == GL_FLOAT || attr.normalized) continue;
			vertLuaVBO->vbo->Bind(GL_ARRAY_BUFFER);
			glVertexAttribIPointer(5, attr.size, attr.type, vertLuaVBO->elemSizeInBytes, reinterpret_cast<void*>(static_cast<intptr_t>(attr.pointer + vertLuaVBO->elemSizeInBytes)));
			vertLuaVBO->vbo->Unbind();
		}
	}

	if (result.instCount == 0)
		glDrawArrays(mode, result.baseIndex, result.drawCount);
')
}
