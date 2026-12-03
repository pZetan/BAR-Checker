    @{ name    = 'DK-mapsquare-offset-after-600'
       cluster = 'P4-36 (row 677) - a shipped DumpKeep anchor matched zero lines: mapSquare'
       collector = "the DumpState windows (dump855-858, dump1320-1323) filtered by chk3-run.ps1's DumpKeep anchors; the unit line 'heading: N, mapSquare: M' is kept by the 'heading: ' anchor since 2 Sep 2026"
       file    = 'rts\Sim\Units\Unit.cpp'
       find    = "	mapSquare = CGround::GetSquare((params.pos).cClampInMap());"
       repl    = "	mapSquare = CGround::GetSquare((params.pos).cClampInMap()) + ((gs->frameNum > 600) ? 1 : 0);"
       # CUnit::PreInit (Unit.cpp:242) is the only writer of mapSquare besides the
       # transport hand-over (:724), so a unit created past f=600 keeps a mapSquare one
       # square off for life. The wrapper's old anchor "mapSquare: " matched NOTHING:
       # IsDumpKept trims and tests StartsWith (chk3-run.ps1:219-224) and the dump writes
       # "heading: N, mapSquare: M" on one line, so the field was never compared (row
       # 677's defect). The anchor is now "heading: " (chk3-run.ps1:188).
       # MEASURED 3 Sep 2026: exit 1, exactly the 10 dump blocks differ (5 per window),
       # nothing else: window 855-858 has 801 differing lines, 800 of them heading/
       # mapSquare lines with mapSquare +1 and the heading unchanged (of 1987 such lines;
       # the units born after f=600) plus the R4-dropped gameID line; window 1320-1323
       # 46 lines, 45 of them the same shape (of 875); every S/U/L/EV block identical;
       # all ph lines ok. (control baseline-v3 of runs-v3/20260903-000222-check vs broken
       # runs-v3/20260903-011121-quick)
       expectedKinds = @('heading')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'mapSquare of every unit born after f=600 is off by one in the dumps, the heading beside it unchanged' },
