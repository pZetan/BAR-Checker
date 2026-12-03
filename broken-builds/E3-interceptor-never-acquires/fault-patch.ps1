    @{ name    = 'E3-interceptor-never-acquires'
       cluster = 'E3 - interceptors acquiring; the anti-nuke never acquires an incoming projectile'
       collector = "S-stream p records (field 11 = GetProjectileIsIntercepted, chk3_oracle.lua:219) and the raw StockpileChanged deliveries of the anti-nuke (chk3_oracle_ui.lua:130)"
       file    = 'rts\Sim\Misc\InterceptHandler.cpp'
       find    = "			if (!p->CanBeInterceptedBy(wDef))"
       repl    = "			if (gs->frameNum > 500 || !p->CanBeInterceptedBy(wDef))"
       # CInterceptHandler::Update (InterceptHandler.cpp:33-): every interceptable is
       # skipped past f=500, so no AddIncomingProjectile ever happens. Guard at 500,
       # not 600: acquisition is immediate at launch (AddInterceptTarget calls
       # Update(true), InterceptHandler.cpp:139-149) and the f=300 order's shot
       # leaves around f=560 - a first build guarded at 600 ran 1653 blocks
       # identical (the nuke was already acquired). Content: the restored f=300
       # 'nuke-launch' phase, second silo on land at (1920,5760), anti-nuke on land
       # at (384,1920), target (384,1152) inside its 2000 coverage (2 Sep 2026).
       # BUILD NOTE: build-one.ps1's restore failed with 'user-mapped section open';
       # the source was restored from this .orig by hand AND re-touched (21:20:06),
       # verified byte-identical, before any later build.
       # MEASURED 2 Sep 2026: exit 1, 1035 of 1653 blocks, first divergent block
       # '#B S 600' / '#B EV 600' (S 0..S 540 identical); silo-2 projectile intercepted
       # flag 0 in every block against control 1 from S 600 through S 780; the
       # control's 'StockpileChanged 26456 17 0 1 1 0' at EV 600 (interceptor fired)
       # is absent; the nuke flies on through S 840-960 toward (384,1152) where the
       # control's vanished after S 780; all ph lines ok.
       # (control baseline-v3 of runs-v3/20260902-203636-check vs broken runs-v3/20260902-212006-quick)
       expectedKinds = @('f', 'pc', 'u', 'wpn', 'p', 'mt', 'rp', 't', 'cmd', 'w', 'q', 'sel', 'hm', 'los', 'ulife', 'FeatureCreated', 'FeatureDestroyed', 'ids', 'selsorted', 'selcount', 'UnitCommand/64', 'UnitCmdDone', 'UnitDestroyed', 'UnitDamaged/64', 'UnitLeftLos', 'UnitEnteredLos', 'UnitSeismicPing', 'UnitLeftRadar', 'grp', 'UnitEnteredRadar', 'UnitIdle', 'GroupChanged', 'UnitEnteredAir', 'UnitLeftAir', 'StockpileChanged', 'midPos', 'xdir', 'zdir', 'ydir', 'absWeaponPos', 'oldSlowUpPos', 'oldUpdatePos', 'heading', 'relWeaponMuzzlePos', 'relAimFromPos', 'relAimPos', 'relMidPos', 'physicalState', 'SleepingThreads', 'centerNormals', 'faceNormals', 'genState', 'heightmap', 'smoothMesh', 'visible', 'orderTarget->id', 'WaitingThreads', 'SYNCRESPONSE')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'intercepted flag never set; anti never fires; nuke completes its flight' },
