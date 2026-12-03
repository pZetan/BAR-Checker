    @{ name    = 'A4-pool-page-shuffled'
       cluster = 'A4 - unit-id + pool-page recycling ((address,id) double-recycle): the ADDRESS half, measured'
       collector = 'intended probe of the L-stream selection/membership surface. MEASURED OUTCOME: full-length PASS, 1653 blocks identical - pool-page identity is contract-internal'
       file    = 'rts\Sim\Units\UnitHandler.cpp'
       # Raw-allocates a dummy pool slot before every post-f=600 mobile-unit alloc
       # and frees it afterward: the real unit lands on the next free page and the
       # pool free-list order permutes for the rest of the run (raw allocMem/freeMem,
       # no ctor/dtor side effects). gs resolves in this TU.
       find    = "	return (unitMemPool.alloc<CUnit>());"
       repl    = "	{ void* w4apage = (gs->frameNum > 600) ? unitMemPool.allocMem(sizeof(CUnit)) : nullptr; CUnit* w4aunit = unitMemPool.alloc<CUnit>(); if (w4apage != nullptr) unitMemPool.freeMem(w4apage); return w4aunit; }"
       # MEASURED 2 Sep 2026 (runs-v3/20260902-072527-quick): PASS, 1653 blocks
       # identical. No recorded surface nor the sim depends on unit pool-page
       # identity - page permutation is something a legitimate allocator
       # improvement may freely do. A4's id half is proven on the L-stream by
       # O097-idpool-extract-skips-first-free and A3F015-fresh-selection-entry-
       # erased; a page-side DEFECT can only surface as id-resolution corruption
       # (W23-wrong-identity-for-id catches it) or a crash (exit/completeness
       # arms). Retained as the address-independence measurement backing the A4
       # row in coverage-mapping-vetted.csv.
       # LIVENESS 2 Sep 2026 (handoff item 9, static): the patched return is the plain-CUnit
       # branch of CUnitHandler::NewUnit (UnitHandler.cpp:67-90), reached from
       # UnitLoader.cpp:106 for every unit created; the baseline's S records show 1481 units
       # whose first record is after '#B S 600' (earliest at S 660), so the gs->frameNum > 600
       # branch executed for each of them. Live fault, no surface by design (page identity is
       # contract-internal).
       expectedExit = 0   # behaviour-preserving change: the wrapper must PASS (sweep sentinel)
       sigName = 'no surface moves by design; retained measurement, expected exit 0 in sweeps' },
