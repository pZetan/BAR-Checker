    @{ name    = 'N2-028-sound-sample-moves-object'
       cluster = 'N2-028 Sound isolation - the leak half: the rendered leg''s sound channel writes to the synced object it is asked to play a sample for (its position moves 0.25 elmos in x on every unit sound), so machine-local sound work changes authoritative gameplay on the sound-active leg only'
       collector = 'every synced record of the gui leg (''#B S'' / ''SD'' / ''U'' / dumps / id 33) against the embedded baseline, and the h1/gui leg-agreement arm (the headless legs run the null sound system, rts/System/Sound/ISound.cpp:94, whose channel does nothing, rts/System/Sound/Null/NullAudioChannel.h:22-23)'
       file    = 'rts\System\Sound\OpenAL\AudioChannel.cpp'
       # AudioChannel::PlayRandomSample(const GuiSoundSet&, const CWorldObject*) (AudioChannel.cpp:157) is the
       # overload synced code calls for unit sounds (Unit.cpp:2398 activate, :2415 deactivate, GroundMoveType.cpp:
       # 1015/:2474, Builder.cpp:958, Factory.cpp:205, Weapon.cpp:1269 fire); it forwards the object's position and
       # speed. The build makes it write to the object first (`pos.x += 0.25f` through a const_cast) - sound work
       # touching synced state. The translation unit has no GlobalSynced include, so the fault is guard-free; the
       # gui leg (sound thread on, console '[Sound] [ISound::Initialize] spawning sound-thread') diverges from
       # its first unit sound, the headless legs (NullAudioChannel) never run it. No checker addition: the
       # sound-active / sound-disabled pair the idea asks for IS the gui / headless leg pair of every check,
       # and the arm is the existing synced-record comparison plus leg agreement.
       find    = 'void AudioChannel::PlayRandomSample(const GuiSoundSet& soundSet, const CWorldObject* obj) { PlayRandomSample(soundSet, obj->pos, obj->speed); }'
       repl    = 'void AudioChannel::PlayRandomSample(const GuiSoundSet& soundSet, const CWorldObject* obj) { const_cast<CWorldObject*>(obj)->pos.x += 0.25f; PlayRandomSample(soundSet, obj->pos, obj->speed); }'
       # MEASURED 7 Sep 2026, -Mode check -GuiExe spring-broken.exe (stock headless legs), runs-v3/20260907-070506-check
       # vs control runs-v3/20260907-060931-check: h1, h4 and h32 PASS; the gui leg differs from '#B S 0' on -
       # the first unit sound moves unit 6800 from x 1500.0 to 1500.25 ('u 6800 52 0 0 0080bb44 ...' -> '... 0088bb44
       # ...') and the divergence spreads through the whole game: 1121 of 1659 blocks differ (chk_results=758,
       # chk_results_ui=352, both dumps, net=1); leg agreement h1/gui lost after 2 identical blocks (h1/h4 and
       # h1/h32 hold 1374). Wrapper "gui: FAIL - block 'chk_results_ui|#B L 0' differs [1121 differ, 0 missing,
       # 0 extra of 1659; by stream: chk_results=758 chk_results_ui=352 dump855-858=5 dump1320-1323=5 net=1]
       # kinds: chk_results[f=1771186 pc=201428 u=126812 fori=90242 ori=56448 wpn=39542 p=7466 mt=4939 cmd=3228
       # act=2998 rp=2480 t=1852 w=852 q=438 hm=434 selids=404 seldefs=402 seltally=402 sel=400 los=42 ai=19
       # umf=18 ulife=11] chk_results_ui[trk=267832 pc=95444 u=62744 FeatureCreated=3654 FeatureDestroyed=3092
       # ids=926 cmd=857 ...]", 'LEGS h1/gui: first differing block chk_results_ui|#B L 0 (after 2 identical)',
       # 'OVERALL: FAIL [98.7s wall]', exit 1.
       needsFullMatrix = $true   # detects on another leg than h1 or between legs; the sweep runs -Mode check for it
       expectedKinds = @('u', 'ori', 'f', 'fori', 'pc', 'wpn', 'p', 'mt', 'cmd', 'act', 'rp', 't', 'w', 'q', 'hm', 'selids', 'seldefs', 'seltally', 'sel', 'los', 'ai', 'umf', 'ulife', 'trk', 'FeatureCreated', 'FeatureDestroyed', 'ids')   # record kinds this build must move, copied from the FAIL line's kinds: part
       sigName = 'the gui leg''s synced game diverges from its first unit sound (unit 6800 x +0.25 at S 0) while the headless legs stay on the baseline; leg agreement h1/gui lost after 2 blocks' },
