    @{ name    = 'FPOS-feature-position-read-shift'
       # Minimal note written 4 Sep 2026: this build predates the case notes and its patch
       # text was never recorded; the vetted rows that cite it hold its evidence.
       # Added so the sweep can compare its exit code and moved record kinds.
       expectedKinds = @('f', 'pc', 'u', 'wpn', 'w', 'p', 'q', 'mt', 'cmd', 'FeatureDestroyed', 'FeatureCreated', 'UnitSeismicPing', 'midPos', 'ydir', 'zdir', 'xdir', 'absWeaponPos', 'relAimFromPos', 'relWeaponMuzzlePos', 'genState', 'relAimPos', 'relMidPos', 'SYNCRESPONSE')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'see the vetted rows citing this build' },
