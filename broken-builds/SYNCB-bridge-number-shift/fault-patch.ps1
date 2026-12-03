    @{ name    = 'SYNCB-bridge-number-shift'
       # Minimal note written 4 Sep 2026: this build predates the case notes and its patch
       # text was never recorded; the vetted rows that cite it hold its evidence.
       # Added so the sweep can compare its exit code and moved record kinds.
       expectedKinds = @('syncb', 'FeatureCreated', 'FeatureDestroyed', 'UnitDestroyed')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'see the vetted rows citing this build' },
