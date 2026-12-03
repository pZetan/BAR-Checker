    @{ name    = 'D8-halve-unitidle'
       cluster = 'D8 - idle transitions are not delivered'
       collector = 'EV UnitIdle (1,938 records in the baseline)'
       file    = 'rts\System\EventHandler.h'
       # THE CALL SITES ARE UNPATCHABLE: eventHandler.UnitIdle(owner) occurs TWICE in
       # CommandAI.cpp with textually identical surroundings, and the only
       # distinguishing context spans lines. A multi-line find is not supported -
       # injection_cases_parsed extracts ONE quoted string and does not evaluate
       # PowerShell concatenation, so it would parse to its first segment and defeat
       # GATE 7 rather than satisfy it. The DISPATCH has a unique anchor instead:
       # 'UNIT_CALLIN_NO_PARAM(UnitIdle)' carries no trailing semicolon, unlike its
       # neighbours, and occurs exactly once.
       # The replacement is the macro's OWN expansion, copied from :431-443, plus one
       # guard. GUARD-FREE BY NECESSITY: EventHandler.h has no gs-> and does not
       # include GlobalSynced.h, so a frame guard would not compile - the same
       # constraint the W21 case hit in GroupHandler.cpp, and the same answer.
       find    = 'UNIT_CALLIN_NO_PARAM(UnitIdle)'
       repl    = 'inline void CEventHandler::UnitIdle(const CUnit* unit) { if ((unit->id % 2) == 0) return; const auto unitAllyTeam = unit->allyteam; for (size_t i = 0; i < listUnitIdle.size(); ) { CEventClient* ec = listUnitIdle[i]; if (ec->CanReadAllyTeam(unitAllyTeam)) ec->UnitIdle(unit); i += (i < listUnitIdle.size() && ec == listUnitIdle[i]); } }'
       sig     = { param($ctl, $run)
                   ((Count-Ev $run 'UnitIdle') -lt (Count-Ev $ctl 'UnitIdle')) -and
                   ((Count-Ev $run 'UnitIdle') -gt 0) }
       expectedKinds = @('UnitIdle')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'UnitIdle delivery count roughly halved - odd-id units still deliver, even-id units do not' },

