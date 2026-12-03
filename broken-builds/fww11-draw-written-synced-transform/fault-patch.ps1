    @{ name    = 'fww11-draw-written-synced-transform'
       cluster = 'FW-W11 (of the 18) - LocalModelPiece synced transforms written by the draw side'
       collector = 'LEG AGREEMENT, gui vs headless: the gui leg draws and the headless legs never do'
       file    = 'rts\Rendering\Models\LocalModelPiece.cpp'
       # modelSpaceTra is declared 'mutable Transform modelSpaceTra;' and commented
       # '(SYNCED)' in LocalModelPiece.hpp:104, so a draw-side reader writing it is exactly
       # the class FW-W11 names. Tying the write to CALL COUNT makes it draw-dependent by
       # construction: the gui leg queries piece transforms every rendered frame, headless
       # never renders at all.
       # FIRST ATTEMPT was DETECTED-UNATTRIBUTED and the miss is instructive: a
       # 'static unsigned' call counter in GetModelSpaceTransform() is shared across
       # worker threads, so the HEADLESS legs disagreed with each other too. That is a
       # data race, not FW-W11's shape, and the signature correctly refused it.
       # GetEffectivePrevModelSpaceTransform() has exactly ONE caller -
       # Rendering/Common/ModelDrawerData.h:194 - which is pure draw side. Headless never
       # reaches it, so writing the SYNCED transform there is literally 'a synced transform
       # populated by the draw thread', and only the gui leg is affected.
       # THIRD attempt. Writing modelSpaceTra directly was MISSED: UpdateParentMatricesRec()
       # recomputes it from pieceSpaceTra, which is itself recomputed from pos/rot/scale, so
       # the write was erased before any synced consumer read it. The persistent source is
       # `pos` (LocalModelPiece.hpp:106). Perturbing that from the draw-only accessor, and
       # marking the piece dirty so the chain recomputes, gives a draw-side write that
       # actually reaches GetPiecePos -> weapon vectors -> the synced streams.
       find    = 'Transform LocalModelPiece::GetEffectivePrevModelSpaceTransform() const' + [char]10 + '{'
       repl    = 'Transform LocalModelPiece::GetEffectivePrevModelSpaceTransform() const' + [char]10 + '{' + [char]10 + '	const_cast<LocalModelPiece*>(this)->pos.x += 0.0001f;' + [char]10 + '	const_cast<LocalModelPiece*>(this)->SetDirty();'
       needsFullMatrix = $true
       # The signature is the SHAPE of the disagreement, not merely that one exists: gui
       # must part company with the headless legs while those still agree with each other.
       sigOut  = { param($out) ($out -match 'LEGS h1/gui') -and -not ($out -match 'LEGS h1/h4') -and -not ($out -match 'LEGS h1/h32') }
       sigName = 'gui parts company with the headless legs while they still agree'
       # NOT REPRODUCIBLE IN THIS ENGINE, after three attempts, and the reason is worth more
       # than the result would have been:
       #   1. a static call counter in GetModelSpaceTransform() - shared across worker
       #      threads, so the HEADLESS legs disagreed with each other too. A data race,
       #      not FW-W11's shape; the signature refused it (DETECTED-UNATTRIBUTED).
       #   2. writing modelSpaceTra from the draw-only accessor - erased by
       #      UpdateParentMatricesRec(), which recomputes it from pieceSpaceTra. PASS.
       #   3. writing the persistent source, pos, from the same accessor - overwritten by
       #      the unit script, which calls lmp.SetPosition() every animation tick
       #      (UnitScript.cpp:305). PASS.
       # FW-W11 describes a CANDIDATE-side coupling: a draw thread writing a synced
       # transform. The base engine has no such path that survives to a recorded value, so
       # there is nothing here to subvert with one line. That is evidence about the base
       # engine, not a hole in the checker - but it does mean FW-W11 stays ANALYTIC, and
       # the gate reports it honestly rather than being softened until it passes.
       skip    = $true },

