    @{ name    = 'F1-los-radius-quartered'
       cluster = 'F1 - LOS radar sonar jammer seismic transitions at scale; ground-LOS radius quartered'
       collector = 'S-stream per-allyteam 8x8 los grid (chk3_oracle.lua:248) plus LOS-quartet EV deliveries'
       file    = 'rts\Sim\Misc\LosHandler.cpp'
       find    = '		case LOS_TYPE_LOS:          return (unit->losRadius      / SQUARE_SIZE) >> mipLevel;'
       repl    = '		case LOS_TYPE_LOS:          return (((unit->losRadius      / SQUARE_SIZE) >> mipLevel) >> ((gs->frameNum > 600) ? 2 : 0));'
       # MEASURED 2 Sep 2026: exit 1, 824 of 1653 blocks, first EV 660; the GRID
       # ITSELF moved - 12 of 2873 los lines differ, first at S 960, coverage
       # bits flipping 1 to 0 where the quartered radius receded. The first build
       # on this surface to move the grid: D6-invert-air-los-mode and
       # W13-los-grid-allyteam-skipped both moved only the LOS-quartet events.
       # (control runs-v3-20260902-134309-check vs broken
       # runs-v3-20260902-134943-quick)
       expectedKinds = @('f', 'pc', 'u', 'wpn', 'p', 'mt', 'rp', 't', 'cmd', 'w', 'q', 'sel', 'los', 'ulife', 'FeatureCreated', 'FeatureDestroyed', 'selsorted', 'selcount', 'UnitEnteredLos', 'UnitLeftLos', 'UnitEnteredRadar', 'UnitCmdDone', 'ids', 'UnitCommand/64', 'UnitDestroyed', 'UnitLeftRadar', 'UnitDamaged/64', 'UnitSeismicPing', 'grp', 'UnitIdle', 'UnitEnteredWater', 'UnitLeftWater', 'GroupChanged', 'UnitLeftAir', 'UnitEnteredAir', 'midPos', 'xdir', 'zdir', 'absWeaponPos', 'oldSlowUpPos', 'heading', 'oldUpdatePos', 'ydir', 'relWeaponMuzzlePos', 'relAimFromPos', 'visible', 'relAimPos', 'relMidPos', 'physicalState', 'orderTarget->id', 'SleepingThreads', 'centerNormals', 'faceNormals', 'genState', 'heightmap', 'smoothMesh', 'WaitingThreads', 'SYNCRESPONSE')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'the sampled los grid loses coverage bits; the quartet events follow' },
