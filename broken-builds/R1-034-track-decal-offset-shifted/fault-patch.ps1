    @{ name    = 'R1-034-track-decal-offset-shifted'
       cluster = 'R1-034 Track decals - the placement half: past f=600 CGroundDecalHandler::AddTrack places every track 16 elmos further along the unit''s front direction than the def''s trackDecalOffset, so the quad corners of every track created or extended after f=600 move'
       collector = 'the ''trk <createMin> <createMax> <4 quad corners> <alpha> <falloff> <ownerDef>'' lines of every ''#B GUIPERLEG'' block on the gui leg (GetAllGroundDecals / GetGroundDecalType ''track'' / GetGroundDecalCreationFrame / QuadPos / Alpha / Owner, id-free and sorted, chk3_oracle_ui.lua projectDraw), compared per-leg against the embedded baseline'
       file    = 'rts\Rendering\Env\Decals\GroundDecalHandler.cpp'
       # CGroundDecalHandler::AddTrack (GroundDecalHandler.cpp:1250) places a track at
       # `newPos + unit->frontdir * decalDef.trackDecalOffset` (:1273), stamps gs->frameNum (:1289) and gives it
       # a lifetime from the def's track strength. The build adds 16 elmos to the offset past f=600. gui binary
       # only: headless legs have GroundDecals off (rts/Rendering/Env/IGroundDecalDrawer.cpp:15
       # headlessValue(false)), so their registry is empty by construction. Checker additions
       # (chk3_oracle_ui.lua, 7 Sep 2026): the sorted, id-free 'trk' lines in projectDraw.
       find    = '	const float3 decalPos = newPos + unit->frontdir * decalDef.trackDecalOffset;'
       repl    = '	const float3 decalPos = newPos + unit->frontdir * (decalDef.trackDecalOffset + ((gs->frameNum > 600) ? 16.0f : 0.0f));'
       # MEASURED 7 Sep 2026, -Mode check -GuiExe spring-broken.exe (stock headless legs), runs-v3/20260907-055522-check
       # vs control runs-v3/20260907-054416-check: on the gui leg the 13 '#B GUIPERLEG' blocks from 720 to 3600
       # differ (every checkpoint at which the registry holds tracks; the registry is empty from 4080 on); a track
       # created before f=600 and extended after it keeps its first corners and moves the later ones ('trk 505
       # 660 0a29fd45 0a3c4c45 d2a2fa45 93a63545 ...' -> 'trk 505 660 0a29fd45 0a3c4c45 5c87fa45 8dac3445 ...'),
       # and the block at 720 holds 7899 track lines against 7829 in the control. h1, h4, h32 PASS (GroundDecals
       # off on headless, empty registries), leg agreement 1374 blocks. Wrapper "gui: FAIL - block
       # 'chk_results_ui|#B GUIPERLEG 720' differs [13 differ, 0 missing, 0 extra of 1659; by stream:
       # chk_results_ui=13] kinds: chk_results_ui[trk=216505]", 'OVERALL: FAIL [100.7s wall]', exit 1.
       needsFullMatrix = $true   # detects on another leg than h1 or between legs; the sweep runs -Mode check for it
       expectedKinds = @('trk')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'track quads created or extended past f=600 sit 16 elmos further along the unit''s front direction on the gui leg: 13 GUIPERLEG blocks from 720 to 3600 differ' },
