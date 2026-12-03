    @{ name    = 'DK-centernormal-corner-skewed'
       cluster = 'row 678 - the dead DumpKeep anchor "normals checksum": the engine writes centerNormals/faceNormals'
       collector = "the DumpState windows filtered by chk3-run.ps1's DumpKeep anchors; the 'centerNormals checksum' and 'faceNormals checksum' lines are kept since 2 Sep 2026 (chk3-run.ps1:198-199)"
       file    = 'rts\Map\ReadMap.cpp'
       find    = "			centerNormalsSynced[y * mapDims.mapx + x] = (fnTL + fnBR).Normalize();"
       repl    = "			centerNormalsSynced[y * mapDims.mapx + x] = (fnTL + fnBR).Normalize() + (((x >= mapDims.mapx - 4) && (y >= mapDims.mapy - 4)) ? float3(0.0f, 0.001f, 0.0f) : ZeroVector);"
       # CReadMap::UpdateFaceNormals (ReadMap.cpp:672-729) stores a skewed centre normal
       # for the 4x4 squares of the south-east corner, at map load and on every update.
       # THE PROVING BUILD for the anchor: the dump hashes the synced centre-normal
       # array directly (DumpState.cpp:743, :793) and nothing in the run ever reads
       # that corner (baseline: no u/f/p record beyond x,z 12200; the corner is water
       # about 83 deep at hm cell (11904,11904)), so ONLY the checksum line can move.
       # Two earlier attempts moved the whole sim from S 120 on and are kept as failed
       # attempts: a face-normal skew on runtime updates (../DK-facenormal-runtime-update-
       # skewed/, faceNormalsSynced feeds the slope map, ReadMap.cpp:755-760) and a
       # centre-normal skew on runtime updates (../DK-centernormal-runtime-update-skewed/,
       # the synced ground-normal reads go through GetSharedCenterNormals,
       # Ground.cpp:486/544).
       # MEASURED 3 Sep 2026: exit 1, exactly the 10 dump blocks differ; in each window
       # the only differing lines are the five 'centerNormals checksum as uint32t' lines
       # (226589208 ctl vs 4236564550 brk at 855-858; 1010248082 vs 4250024183 at
       # 1320-1323) plus the R4-dropped gameID; every S/U/L/EV/net block identical; all ph
       # lines ok. (control baseline-v3 of runs-v3/20260903-000222-check vs broken
       # runs-v3/20260903-012356-quick)
       expectedKinds = @('centerNormals')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'only the centerNormals checksum lines of both dump windows move' },
