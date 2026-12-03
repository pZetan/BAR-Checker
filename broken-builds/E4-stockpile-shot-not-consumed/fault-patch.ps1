    @{ name    = 'E4-stockpile-shot-not-consumed'
       cluster = 'E4 - stockpile build/fire/kill-owner; a fired stockpile shot is not consumed'
       collector = "raw StockpileChanged deliveries (chk3_oracle_ui.lua:130) and the S-stream p records / SD wpn records of the second silo"
       file    = 'rts\Sim\Weapons\Weapon.cpp'
       find    = "		numStockpiled--;"
       repl    = "		if (gs->frameNum <= 600) numStockpiled--;"
       # CWeapon::UpdateFire's stockpile branch (Weapon.cpp:497-500): the shot still
       # fires and StockpileChanged is still raised, but past f=600 the count is not
       # decremented, so the launcher keeps a shot forever and re-fires every reload.
       # Content: the f=300 'nuke-launch' order on the second silo (on land at
       # 1920,5760 since the 2 Sep 2026 content restore) fires ~f=560 and, with the
       # anti-nuke out of ammo, again at ~f=1800; the L view (allyteam 0) receives
       # the silo's StockpileChanged only after globalLOS is granted at game over
       # (~f=1250), so the first recorded delivery is the f=1800 shot.
       # MEASURED 2 Sep 2026: exit 1, 774 of 1653 blocks; '#B EV 1800' reads
       # 'StockpileChanged 717 475 1 1 1 1' against control '... 1 1 1 0'; ten further
       # launches follow (EV 3000, 4140, 5340, 6540, 7740, 8880, 10080, 11280, 12480,
       # each 'old 1 new 1') with silo-2 projectiles in the S stream from S 3000 on
       # (control: none after S 2160); first divergent synced block '#B SD 2880'
       # (the silo's weapon-2 vectors and door piece positions opening for the S 3000
       # shot, 116 wpn/pc lines), 50 identical S blocks before S 3000; all ph
       # lines ok. (control baseline-v3 of runs-v3/20260902-203636-check vs broken
       # runs-v3/20260902-211607-quick)
       expectedKinds = @('pc', 'wpn', 'w', 'q', 'f', 'hm', 'p', 'StockpileChanged', 'FeatureDestroyed', 'SYNCRESPONSE')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'the silo never runs out: StockpileChanged old=new and launches every reload' },
