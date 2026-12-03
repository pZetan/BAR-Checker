    @{ name    = 'F3-levelheightmap-height-offset'
       cluster = 'F3 - Terraform / heightmap change during combat; the direct terrain API levels to the wrong height'
       collector = "S-stream u records of units standing in the f=360 terraform rectangle (chk3_oracle.lua:159) plus the dump DumpKeep 'heightmap checksum' anchor (chk3-run.ps1:187); the 16x16 hm grid (chk3_oracle.lua:266) samples no cell inside the rectangle"
       file    = 'rts\Lua\LuaSyncedCtrl.cpp'
       find    = "			readMap->SetHeight((z * mapDims.mapxp1) + x, height);"
       repl    = "			readMap->SetHeight((z * mapDims.mapxp1) + x, height + 8.0f);"
       # Guard-free: the only in-run caller of LuaSyncedCtrl::LevelHeightMap is the
       # f=360 'terraform' phase (BAR.sdd's callers are common/testing/test_extra_utils.lua
       # and cmd_dev_helpers.lua dev commands, neither runs here).
       # MEASURED 2 Sep 2026: exit 1, 847 of 1653 blocks, first divergent block '#B S 420'
       # ('#B S 0'..'#B S 360' identical - S 360 ships in the same GameFrame as the phase,
       # before units are re-grounded): in-rectangle units read y -36.88/-56.88 against
       # control -44.88/-64.88, 101 of 115 common ids moved; dump 'heightmap checksum'
       # 1930600400 -> 1209560055 (855) and 3154191999 -> 1162881742 (1320); all 141 ph
       # lines identical ('ph 360 terraform ok' stays ok - the API did not raise).
       # (control runs-v3/20260902-144438-check vs broken runs-v3/20260902-161052-quick)
       expectedKinds = @('f', 'pc', 'wpn', 'u', 'w', 'p', 'q', 'mt', 'cmd', 'UnitSeismicPing', 'UnitDamaged/64', 'FeatureDestroyed', 'midPos', 'ydir', 'zdir', 'xdir', 'absWeaponPos', 'relAimFromPos', 'relWeaponMuzzlePos', 'centerNormals', 'faceNormals', 'genState', 'heightmap', 'smoothMesh', 'relAimPos', 'relMidPos', 'oldSlowUpPos', 'oldUpdatePos', 'SYNCRESPONSE')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'in-rectangle unit y shifts +8 from S 420; dump heightmap checksum moves' },
