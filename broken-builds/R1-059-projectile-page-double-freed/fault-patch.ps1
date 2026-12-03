    @{ name    = 'R1-059-projectile-page-double-freed'
       cluster = 'R1-059 Projectile-count scale pressure - the pool-corruption half: the projectile release path frees a page twice, so the pool hands the same page to two later projectiles (the recorded prior occurrence is a deterministic hang from projectile-pool corruption under beam fire); the cap-scale half is outside the wall-time budget by the idea''s own record'
       collector = 'the wrapper''s exit-code arm (FAIL-EXIT) and stream-completeness arm (short output = FAIL); the S/U ''p'' lines (GetProjectilesInRectangle over the whole map) are the projection that would carry a surviving corruption'
       file    = 'rts\Sim\Projectiles\ProjectileHandler.cpp'
       # The release path itself: CProjectileHandler::DestroyProjectile frees the projectile's
       # StaticMemPool page (ProjectileHandler.cpp:322 projMemPool.free). Past f=600 every 64th
       # synced projectile release frees its page a second time (raw freeMem after the destructor
       # already ran), so the pool's free list holds that page twice and two later projectiles
       # share it. gs resolves in this TU.
       find    = '		projectiles[false].Del(p->id);' + [char]10 + '	}' + [char]10 + '' + [char]10 + '	projMemPool.free(p);'
       repl    = '		projectiles[false].Del(p->id);' + [char]10 + '	}' + [char]10 + '' + [char]10 + '	{ CProjectile* chkq = p; const bool chks = p->synced; projMemPool.free(p); static int chkc = 0; if (gs->frameNum > 600 && chks && ((++chkc) % 64) == 0) projMemPool.freeMem(chkq); }'
       # MEASURED 5 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260905-215116-quick
       # vs control runs-v3/20260905-104634-check: '[f=0000626] Error: Spring ... has crashed',
       # 'Exception: Access violation (0xc0000005)' 26 frames after the guard opens; the stream ends at
       # '#B PERLEG 600' + '#B SHUTDOWN 0' (53 of 843 synced blocks); '[h1] FAIL-EXIT(-1073740791)
       # exit=-1073740791 dumps=0', 'QUICK RESULT: FAIL-EXIT(-1073740791)', exit 1. The console's
       # stack trace is not symbolizable for this run: the executable was built at 12:38 and twenty-two
       # later builds replaced engine-build\RelWithDebInfo\spring-headless.pdb before the run
       # (the trace names skirmishAiCallback_Group_isSelected / Assimp symbols), so only the frame,
       # the exception and the exit code are cited.
       # No expectedKinds: a FAIL-EXIT verdict carries no 'kinds:' part (as PROCDEATH-nonzero-exit).
       sigName = 'a projectile page freed twice past f=600: access violation at f=626, FAIL-EXIT, stream ends at PERLEG 600' },
