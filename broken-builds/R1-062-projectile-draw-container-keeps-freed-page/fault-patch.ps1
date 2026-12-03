    @{ name    = 'R1-062-projectile-draw-container-keeps-freed-page'
       cluster = 'R1-062 Visual-effect creation load on the rendered leg - the destructible-projectile half: the projectile handler stops telling the draw container about destroyed projectiles past f=600, so the draw loop''s per-projectile pass dispatches on freed projectiles (the idea''s recorded draw-side access-violation class)'
       collector = 'the wrapper''s exit-code arm (FAIL-EXIT) and stream-completeness arm (short output = FAIL) on every leg; the draw containers are walked on the headless legs too (CWorldDrawer::Update from CGame::UpdateUnsynced), so the crash lands on h1 as well as on the rendered leg'
       file    = 'rts\Sim\Projectiles\ProjectileHandler.cpp'
       # CProjectileHandler's release path raises eventHandler.RenderProjectileDestroyed(p) so that
       # CProjectileDrawer drops the projectile from its draw container before the object is freed. Past
       # f=600 the event is skipped; the container keeps the freed projectile and the next
       # CProjectileDrawer::UpdateDrawFlags pass (a for_mt lambda, ProjectileDrawer.cpp:400) dereferences
       # it. gs resolves in this TU. Built for both targets (-Target both): the sweep runs the headless
       # exe in quick mode; spring-broken.exe is retained beside it as the rendered-leg evidence.
       find    = '	eventHandler.RenderProjectileDestroyed(p);'
       repl    = '	if (gs->frameNum <= 600) eventHandler.RenderProjectileDestroyed(p);'
       # MEASURED 6 Sep 2026. Quick, -Mode quick -HeadlessExe spring-broken-headless.exe,
       # runs-v3/20260906-005628-quick vs control runs-v3/20260906-004424-check (the restored a437ae7b content, before the f=12960 R1-012 phases were added; the build was re-judged as declared in the 6 Sep 2026 01:44 sweep on the final content): '[f=0000601] Error:
       # Exception Address', 'Access violation', '[h1] FAIL-EXIT(-1003) exit=-1003 dumps=0', 'QUICK RESULT:
       # FAIL-EXIT(-1003)', exit 1. Full matrix, both binaries (-Mode check -HeadlessExe
       # spring-broken-headless.exe -GuiExe spring-broken.exe), runs-v3/20260906-005726-check: '[h1]
       # FAIL-EXIT(-1003)' at f=601, '[h4] FAIL-EXIT(-1073741819)' at f=603, '[h32] FAIL-EXIT(-1073741819)'
       # at f=603, '[gui] FAIL-EXIT(-1073741819)' at f=615 (worker-thread access violation), exit 1 after
       # 54 s. The gui trace in that run is symbolized from spring.pdb, which no later build replaced:
       # ProjectileDrawer.cpp:400 UpdateDrawFlags lambda <- ThreadPool.h:693 ForTaskGroup::ExecuteStep <-
       # ThreadPool.cpp:187 ThreadPool::DoTask. The headless trace of the 6 Sep runs is not symbolizable
       # (two later headless builds replaced spring-headless.pdb); the headless stack was symbolized in the
       # first measurement made right after the build, runs-v3/20260905-232731-quick (5 Sep 2026, crash at
       # f=602): (0) ProjectileDrawer.cpp:400 CProjectileDrawer::UpdateDrawFlags lambda, (1)
       # ThreadPool.h:772 for_mt, (2) WorldDrawer.cpp:225 CWorldDrawer::Update, (3) Game.cpp:1419
       # CGame::UpdateUnsynced, (4) Game.cpp:1436 CGame::Draw.
       # No expectedKinds: a FAIL-EXIT verdict carries no 'kinds:' part (as PROCDEATH-nonzero-exit).
       sigName = 'the draw container keeps a freed projectile past f=600: access violation in CProjectileDrawer::UpdateDrawFlags within fifteen frames on every leg, FAIL-EXIT' },
