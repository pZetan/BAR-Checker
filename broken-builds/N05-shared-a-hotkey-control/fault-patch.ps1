# N05 (review row 24; the operator's answers 6 and 16 of 30 Sep 2026): the matched control scaffold of a dead unit's id kept in its group (group 2 of team 0's handler) ninety frames longer, once; the L block's 'grp 2' line and the tick's 'group 2' select consume it. Re-gated from the test session's scene (groups 5-9, its own Spring.SelectUnit content) onto the checker's churn on the
# host legs (id == 5 -> id == 2; the patched file otherwise as imported into broken-builds\N05-originals). A control must PASS.
@{
name='N05-shared-a-hotkey-control'
target='headless'
expectedExit=0
expectedKinds=@()
cluster='N05'
needsFullMatrix=$false
requiredLeg='h1'
collector='a dead unit''s id kept in its group (group 2 of team 0''s handler) ninety frames longer, once; the L block''s ''grp 2'' line and the tick''s ''group 2'' select consume it'
changes=@(@{file='rts/Game/UI/Groups/Group.cpp';findFile='0-pristine.cpp';replFile='0-patched.cpp'})
}
