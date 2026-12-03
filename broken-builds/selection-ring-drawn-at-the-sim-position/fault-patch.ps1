# Review row 62 (30 Sep 2026; the operator's answer 17 of the same day): the stock selection graphic drawn with its moving
# model. The graphic drawn for the selection that follows the unit is Attack Range GL4's nano (build-range) ring of the
# selected armck (gui_attackrange_gl4.lua colorConfig.nano; weapon_range_rings_unified_gl4.vert.glsl:232 centres it on the
# engine's per-unit uniform drawPos). The base fills that uniform every draw from the unit's DRAWN position
# (CModelDrawerDataBase::UpdateObjectUniforms, ModelDrawerData.h:213: uni.drawPos = o->drawPos, the interpolated position
# of UnitDrawerData.cpp:375), so ring and model move together. THIS BUILD, past frame 400 and for a selected unit, fills it
# from the unit's sim position instead - the graphic stands apart from the model whenever the unit moved this frame. The
# gui2 c2select hold (471) holds the paused draw at offset 0.5 over a unit that alternates between two spots every frame
# (the plate scene's pattern): the model draws at the midpoint A, the ring at the frame's spot (B or C), where the base
# draws it at A. Gate 400: the churn's selections (121-290 on gui2) stay as they are.
@{
name = 'selection-ring-drawn-at-the-sim-position'
file = 'rts\Rendering\Common\ModelDrawerData.h'
target = 'spring'
expectedExit = 1
expectedKinds = @('ring')   # MEASURED 30 Sep 2026, runs-v3/20260930-225055-check: gui2 cap 'ring c2select at B' (base A) - the nano ring at the sim endpoint
cluster = 'review row 62: the stock selection graphic apart from its moving model'
collector = "the gui2 c2select capture's 'ring' line (the nano ring's union box centre labelled among A and B, else X)"
find = @('		uni.drawPos = float4{ o->drawPos, o->heading * math::PI / SPRING_MAX_HEADING };
')
repl = @('		// ONE FAULT (review row 62, 30 Sep 2026): past frame 400 a SELECTED unit''s uniform drawPos - what the stock selection
		// graphics centre on - is filled from its sim position instead of its drawn (interpolated) position, so the
		// graphic stands apart from the model whenever the unit moved this frame
		if constexpr (std::is_same_v<T, CUnit>) {
			if (gs->frameNum > 400 && o->isSelected)
				uni.drawPos = float4{ o->pos, o->heading * math::PI / SPRING_MAX_HEADING };
			else
				uni.drawPos = float4{ o->drawPos, o->heading * math::PI / SPRING_MAX_HEADING };
		} else {
			uni.drawPos = float4{ o->drawPos, o->heading * math::PI / SPRING_MAX_HEADING };
		}
')
}
