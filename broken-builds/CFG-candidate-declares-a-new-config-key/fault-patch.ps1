    @{ name    = 'CFG-candidate-declares-a-new-config-key'
       # PROSE CLUSTER ON PURPOSE, same as UT-A2. A3F002 / A3F062 / A3F043 are CAND-ARM,
       # and the id goes in only after this case shows the collector actually catches it.
       cluster = 'a candidate build declaring a per-machine config key the base does not have'
       collector = 'net view #B CONFIGMETAPERLEG 0 - MEASURED 320 declared keys in the control'
       file    = 'rts\Game\Camera\DollyController.cpp'
       # A3F002 / A3F062 / A3F043 are all blocked on one inference: 'per-machine
       # springsettings key absent from base'. VERIFIED that the keys really are absent -
       # emptyRejectEnabled and CobPredecode appear ZERO times in the base engine source
       # and zero times in the recorded config metadata. So the premise is TRUE.
       # THE INFERENCE FROM IT IS NOT. The checker exists to test a CANDIDATE, and the
       # base does not need the key for the candidate declaring it to be visible:
       # chk3-run.ps1:1036-1045 builds #B CONFIGMETAPERLEG 0 from a JSON dump of EVERY
       # declared config key (name, type, defaultValue, safemodeValue, deprecated), and
       # that block is in h1.digests, so it is compared against baseline.
       # This case makes the engine declare one extra key and asks whether that is
       # actually caught - which is the detection path those three rows depend on.
       find    = 'CONFIG(float, CamDollyFOV).defaultValue(45.0f);'
       repl    = 'CONFIG(float, CamDollyFOV).defaultValue(45.0f); CONFIG(int, InjectedProbeKey).defaultValue(0);'
       sig     = { param($ctl, $run)
                   ((Count-CfgmetaKeys $ctl) -gt 0) -and
                   ((Count-CfgmetaKeys $run) -gt (Count-CfgmetaKeys $ctl)) }
       expectedKinds = @('cfgmeta')   # record kinds this build must move (sweep signature: kinds moved in every sweep so far, collateral kinds trimmed 4 Sep 2026)
       sigName = 'the declared config-key list grew - the candidate-only key is visible in the compared block' }
