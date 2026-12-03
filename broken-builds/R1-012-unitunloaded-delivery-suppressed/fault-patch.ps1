    @{ name    = 'R1-012-unitunloaded-delivery-suppressed'
       cluster = 'R1-012 Transport deliveries - the UnitUnloaded delivery of a transport that dies with cargo is lost (the headless half: delivery set differs); the crash half is attempted by the sibling build R1-012-transportee-death-bookkeeping-lost'
       collector = 'the raw ''UnitUnloaded <unit> <def> <team> <transport>'' line in the ''#B EV'' blocks (chk3_oracle_ui.lua:114) compared by the wrapper against the embedded baseline'
       file    = 'rts\Sim\Units\Unit.cpp'
       # CUnit::ReleaseTransportees delivers UnitUnloaded for every carried unit when the transport
       # dies (Unit.cpp:826); the f=330 'transport+silo-death+features' phase destroys a loaded
       # transport (the f=270 phase attached a stunned cargo). Past f=300 the delivery is skipped.
       # gs resolves in this TU.
       find    = '			eventHandler.UnitUnloaded(transportee, this);'
       repl    = '			if (gs->frameNum <= 300) eventHandler.UnitUnloaded(transportee, this);'
       # MEASURED 5 Sep 2026, -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260905-132746-quick
       # vs control runs-v3/20260905-104634-check: '#B EV 360' loses the line 'UnitUnloaded 14334 182 0
       # 1266' (the released cargo of transport 1266); the released unit then takes a different path
       # ('UnitLeftAir 14334 182 0' appears) and S 360 differs; 1075 of 1654 blocks differ, 0 missing.
       # Wrapper "QUICK (incomplete): FAIL - block 'chk_results_ui|#B EV 360' differs", exit 1.
       expectedKinds = @('u', 'pc')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'the transport-death UnitUnloaded delivery vanishes from EV 360 and the released cargo diverges' },
