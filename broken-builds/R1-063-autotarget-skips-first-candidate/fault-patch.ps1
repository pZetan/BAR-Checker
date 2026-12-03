    @{ name    = 'R1-063-autotarget-skips-first-candidate'
       cluster = 'R1-063 Weapon-target churn on dying and shared targets - the target-choice manifestation: automatic targeting picks a different unit from the same candidate list'
       collector = 'the SD ''wpn'' lines (chk3_oracle.lua projectSyncedDeep: per weapon, Spring.GetUnitWeaponVectors plus Spring.GetUnitWeaponTarget type / isUserTarget / target id plus reloadState) and the S/U ''p'' projectile lines, compared by the wrapper against the embedded baseline'
       file    = 'rts\Sim\Weapons\Weapon.cpp'
       # CWeapon::AutoTarget (Weapon.cpp:720) walks the candidate list GenerateWeaponTargets sorts
       # by priority and takes the first good target. Past f=600 the first candidate is skipped
       # whenever there is more than one, so weapons that retarget after a target dies, and
       # weapons sharing a target, choose differently. Continuous combat past f=600 supplies the
       # churn; the f=1080 SetUnitTarget writes are inert on side 1 (team-dead by then, see the
       # oracle's comment) so the automatic path is the live one. gs resolves in this TU.
       find    = '		CUnit* unit = targetPairs[i].second;'
       repl    = '		CUnit* unit = targetPairs[i].second; if (gs->frameNum > 600 && i == 0 && n > 1) continue;'
       # MEASURED 5 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260905-123956-quick
       # vs control runs-v3/20260905-104634-check: S 600 identical; first divergent '#B S 660' (3 extra
       # u lines: different units survive) and '#B SD 720' where 201 ctl-only / 200 run-only wpn lines
       # carry different target ids for the same weapon, e.g. 'wpn 135 1 ... 1 false 26833 726' ->
       # 'wpn 135 1 ... 1 false 1104 726' (target column 26833 -> 1104, same weapon, same
       # reloadState column); 1041 of 1654 blocks differ, 0 missing; kinds wpn=32688 u=100422 p=3718.
       # Wrapper "QUICK (incomplete): FAIL - block 'chk_results_ui|#B EV 660' differs", exit 1.
       expectedKinds = @('wpn', 'u', 'p')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'automatic targeting skips the best candidate past f=600: wpn target ids move from SD 720, u and p follow' },
