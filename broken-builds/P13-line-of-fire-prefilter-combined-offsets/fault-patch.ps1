# Unit 8 idea 6 (the operator's ruling 46, 1 Oct 2026):
# P13's line-of-fire shortcut - CCollisionHandler::SegmentMissesUnit of
# an optimised build's engine.patch (a build the checker passed
# on 28 Sep 2026, runs 20260928-071305-check) - adds the unit's midpoint offset and its collision volume's offset BEFORE
# translating the unit's position, where the engine translates twice (CollisionHandler.cpp Intersect: Translate(relMidPos),
# then Translate(offsets), each a float32 accumulation into the matrix). With a large pair of opposite offsets the engine's
# first translation loses the position's low bits and the second brings a DIFFERENT centre back; the shortcut's sum of
# the offsets is zero and its centre is the position itself. The counterexample: x = 10, midpoint +1e8, offset -1e8
# - the engine's centre 8, the shortcut's 10; a segment inside the engine's box is rejected by the shortcut's slab test
# (its margin ~1.001), so the hit test never runs. THIS BUILD is that shortcut, verbatim from the patch, as a file-local
# function of TraceRay.cpp (the patch declares it in CollisionHandler.h; the body is the same), applied where the patch
# applies it to the engine's own TraceRay::TraceRay - the path CWeapon::HaveFreeLineOfFire takes for a weapon without
# spread (Weapon.cpp:1147-1148, the patch's TraceRayClear is that same scan with the same prefilter). The checker's scene
# 'p13-lof' (chk3_oracle.lua, 4780, Gaia, the flat beach x 984-1008 / z 9300-9620): a blocker (armdrag) at (1000, 9450)
# with relMidPos.x = 2^28 and a box volume offset of -2^28 (half-widths 4, raised 30 above the ground) - the engine's box
# centre is 992 (1000 + 2^28 is 2^28 + 992 in float32), the shortcut's 1000 - and a Gaia laser turret's line of fire from
# (992, y, 9300) to (992, y, 9600) read at the S 4800 checkpoint (Spring.GetUnitWeaponHaveFreeLineOfFire, the explicit
# positions): 'lof 0' on the base (the engine's box blocks it), 'lof 1' under this build (the segment is 8 from the
# shortcut's centre, beyond the half-width 4 and the margin ~1.1). The piece-tree branch, the void and ignore-hits
# branches and the stats counter are as in the patch (the counter is private here and not touched).
@{
name = 'P13-line-of-fire-prefilter-combined-offsets'
file = 'rts\Game\TraceRay.cpp'
target = 'headless'
expectedExit = 1
expectedKinds = @('lof')   # MEASURED 1 Oct 2026: (filled from the proof run)
cluster = 'Unit 8 idea 6: a line-of-fire prefilter that combines the midpoint and volume offsets before translating'
collector = "the S block's 'lof <0|1>' line at 4800 (chk3_oracle.lua projectSynced, the scene 'p13-lof')"
requiredLeg = 'h1'
find = @('#include <algorithm>
#include <vector>
', '					if (!doHitTest)
						continue;

					if (CCollisionHandler::DetectHit(u, u->GetTransformMatrix(true), pos, pos + dir * traceLength, &cq, true)) {
')
repl = @('#include <algorithm>
#include <vector>

// ONE FAULT (Unit 8 idea 6, the operator''s ruling 46, 1 Oct 2026): P13''s line-of-fire shortcut, verbatim from the
// optimised build''s patch (CCollisionHandler::SegmentMissesUnit there): the midpoint offset and the volume offset are added
// BEFORE the translation, where CCollisionHandler::Intersect translates twice; a large pair of opposite offsets then
// gives the engine and the shortcut different centres and the shortcut rejects a hit the engine makes.
static bool ChkP13SegmentMissesUnit(const CUnit* u, const float3& p0, const float3& p1)
{
	const CollisionVolume* v = &u->collisionVolume;

	if (u->IsInVoid())
		return true;

	const CollisionVolume* tv = v;
	float3 relOffset = float3(u->relMidPos) + v->GetOffsets();

	if (v->DefaultToPieceTree()) {
		tv = u->localModel.GetBoundingVolume();
		relOffset = tv->GetOffsets();
	} else if (v->IgnoreHits()) {
		return true;
	}

	const float3 cx = -float3(u->rightdir);
	const float3 cy = float3(u->updir);
	const float3 cz = float3(u->frontdir);
	const float3 t = float3(u->pos) + cx * relOffset.x + cy * relOffset.y + cz * relOffset.z;
	const float3 d0 = p0 - t;
	const float3 d1 = p1 - t;

	const float colMax = std::max({
		math::fabs(cx.x), math::fabs(cx.y), math::fabs(cx.z),
		math::fabs(cy.x), math::fabs(cy.y), math::fabs(cy.z),
		math::fabs(cz.x), math::fabs(cz.y), math::fabs(cz.z)
	});
	const float posMax = std::max({
		math::fabs(p0.x), math::fabs(p0.y), math::fabs(p0.z),
		math::fabs(p1.x), math::fabs(p1.y), math::fabs(p1.z),
		math::fabs(t.x), math::fabs(t.y), math::fabs(t.z)
	});
	const float margin = 1.0f + 1e-4f * colMax * posMax;
	const float3& hs = tv->GetHScales();

	const auto SlabMiss = [&](const float3& c, float h) {
		const float a0 = c.dot(d0);
		const float a1 = c.dot(d1);
		const float lim = h + margin;
		return ((a0 > lim && a1 > lim) || (a0 < -lim && a1 < -lim));
	};

	if (!SlabMiss(cx, hs.x) && !SlabMiss(cy, hs.y) && !SlabMiss(cz, hs.z))
		return false;

	return true;
}
', '					if (!doHitTest)
						continue;

					if (ChkP13SegmentMissesUnit(u, pos, pos + dir * traceLength))
						continue;

					if (CCollisionHandler::DetectHit(u, u->GetTransformMatrix(true), pos, pos + dir * traceLength, &cq, true)) {
')
}
