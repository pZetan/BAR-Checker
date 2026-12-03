    @{ name    = 'C4-command-option-bits'
       cluster = 'C4 - the option bits of a queued command are reported wrongly'
       collector = 'S/U cmd record field 6 - c.options.coded, the field P3-3 added'
       file    = 'rts\Lua\LuaUtils.cpp'
       # P3-3 added this field because without it two commands differing ONLY in
       # their option bits compared equal. Nothing had ever shown it detect anything.
       # CONTROL MEASURED FIRST: 13,178 cmd records, four distinct coded values -
       # 32 (6,428), 0 (3,624), 40 (2,056), 8 (1,070). Bit 4 is never set, so the
       # value 36 does not occur anywhere in the baseline.
       # GUARD-FREE BY NECESSITY: LuaUtils.cpp contains no gs-> at all, so a frame
       # guard would not compile - the W21 constraint again. Keying on the option
       # bits is deterministic and moves only the 32-valued half.
       find    = '	HSTR_PUSH_NUMBER(L, "coded", cmd.GetOpts());'
       repl    = '	HSTR_PUSH_NUMBER(L, "coded", cmd.GetOpts() | ((cmd.GetOpts() == 32) ? 4 : 0));'
       sig     = { param($ctl, $run)
                   ((Count-CmdOpt $run 36) -gt 0) -and ((Count-CmdOpt $ctl 36) -eq 0) }
       expectedKinds = @('cmd')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'the cmd option bits took a value the baseline has never held (36)' },

