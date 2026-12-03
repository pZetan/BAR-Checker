    @{ name    = 'mm3-minimap-icon-size-cached-for-odd-units'
       cluster = 'Minimap unit sizes (operator, 16-17 Sep 2026, idea 3 of 5): "unit spawn in and over time they get smaller to the normal size ... in one of the bug cases not all units decreased in size correctly". Above 4000 units the game''s minimap widget hands the minimap to the engine''s own pass (gui_pip.lua:261-262, 16811) and keeps sending the count-scaled `minimap unitsize` (gui_pip.lua:16853-16857); every dot is then iconScale x unitSizeX in CUnitDrawerGLSL::DrawUnitMiniMapIcons (UnitDrawer.cpp:448-453 -> :342-344). The mechanism of the reported case is unknown; the checker sees the result: dots that did not take the smaller size.'
       collector = 'the gui2 leg''s two paused holds (frame 101 with 45 units, frame 170 after the 8000-unit population; the marker''s drawnby= field names the drawing code) captured from outside the process; per team the count of minimap pixels exactly the team colour, their 4-connected blobs (mm, mmblob) and, since 18 Sep 2026, each exact-colour blob''s box (dots; the hue-band boxes of 17 Sep flapped on the rim) (chk3-run.ps1 Measure-Capture); per-leg digest comparison against the embedded baseline. Stock engine, measured 17 Sep 2026: armflash dots 5x5 (16 px) before, 3x3 (6 px) after; armpw 4x4 (14 px) before, 4x3 (8 px) after.'
       file    = 'rts\Rendering\Units\UnitDrawer.cpp'
       target  = 'spring'    # gui binary only: the minimap is drawn, never simulated
       # An icon-instance cache with a stale scale (the operator''s own guess at the mechanism): the full dot size of
       # every unit is remembered at its first draw, and every odd unit id keeps drawing at that remembered size
       # while the even ids follow the current unitsize. After the population half the dots stay at the frame-101
       # size. Nothing keyed to the scenario or the record.
       find    = '		const float iconScale = CUnitDrawerHelper::GetUnitIconScale(unit);
'
       repl    = '		float iconScale = CUnitDrawerHelper::GetUnitIconScale(unit);
		{
			static std::vector<float> chkFirstSize;   // per unit id: the dot''s full size at its first draw, never refreshed
			if (unit->id >= (int)chkFirstSize.size()) chkFirstSize.resize(unit->id + 1, -1.0f);
			if (chkFirstSize[unit->id] < 0.0f) chkFirstSize[unit->id] = iconScale * minimap->GetUnitSizeX();
			if ((unit->id & 1) && minimap->GetUnitSizeX() > 0.0f) iconScale = chkFirstSize[unit->id] / minimap->GetUnitSizeX();
		}
'
       # Run: -Mode check -GuiExe spring-broken.exe (the gui2 leg is part of every check).
       expectedKinds = @('dots')   # record kinds this build must move (the per-dot boxes of item 3)
       sigName = 'CAPPERLEG 9q: every other dot keeps its frame-101 size after the population' },
