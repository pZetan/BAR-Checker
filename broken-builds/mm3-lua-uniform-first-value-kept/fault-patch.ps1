    @{ name    = 'mm3-lua-uniform-first-value-kept'
       cluster = 'Minimap unit sizes (operator, 16-17 Sep 2026, idea 3 of 5): the minimap widget scales every unit dot by one factor that falls as the unit count grows (gui_pip.lua:10490-10496), sent to its shader as the one-float uniform iconBaseSize through gl.UniformFloat -> LuaShaders::Uniform (LuaShaders.cpp:1060, the only glUniform1f reachable from Lua). The reported bug is dots at the wrong size after that change; the mechanism in the reported case is unknown, the checker sees the result only.'
       collector = 'the gui2 leg''s two paused holds (frame 101 with 45 units, frame 170 after the 8000-unit population) captured from outside the process; per team the count of minimap pixels exactly the team colour, their 4-connected blobs (mm, mmblob) and, since 18 Sep 2026, each exact-colour blob''s box (dots; the hue-band boxes of 17 Sep flapped on the rim) (chk3-run.ps1 Measure-Capture); per-leg digest comparison against the embedded baseline. Stock engine, measured 17 Sep 2026: armflash dots 5x5 (16 px) before, 3x3 (6 px) after; armpw 4x4 (14 px) before, 4x3 (8 px) after.'
       file    = 'rts\Lua\LuaShaders.cpp'
       target  = 'spring'    # gui binary only: gl.Uniform is a draw-path call
       # gl.Uniform(loc, v) with one float: a value cache keyed by the uniform''s NAME that is never invalidated -
       # the first value ever uploaded under a name is re-uploaded on every later call under that name, in any
       # program. No threshold, nothing keyed to the scenario. MEASURED 17 Sep 2026: a cache keyed by (program
       # pointer, location) and one keyed by (GL program id, location) both let the widget''s new scale through
       # (runs-v3/20260917-022831-check, -023346-check: dots shrank exactly as on the stock engine); the widget''s
       # program is not the same object across the population change, so only the name survives.
       find    = '		case 1: {
			glUniform1f(location, luaL_checkfloat(L, 2));
		} break;
'
       repl    = '		case 1: {
			const float v = luaL_checkfloat(L, 2);
			char chkName[128] = { 0 };
			if (activeProgram != nullptr) {
				GLint n = 0; glGetProgramiv(activeProgram->id, GL_ACTIVE_UNIFORMS, &n);
				for (GLint i = 0; i < n; i++) {
					GLsizei len = 0; GLint sz = 0; GLenum ty = 0; char nm[128] = { 0 };
					glGetActiveUniform(activeProgram->id, i, 127, &len, &sz, &ty, nm);
					if (glGetUniformLocation(activeProgram->id, nm) == (GLint)location) { memcpy(chkName, nm, 127); break; }
				}
			}
			static std::vector<std::pair<std::string, float>> chkFirst;   // uniform name -> first value ever uploaded
			float use = v; bool seen = false;
			for (auto& p : chkFirst) { if (p.first == chkName) { use = p.second; seen = true; break; } }
			if (!seen) chkFirst.emplace_back(std::string(chkName), v);
			glUniform1f(location, use);
		} break;
'
       # Run: -Mode check -GuiExe spring-broken.exe (the gui2 leg is part of every check).
       expectedKinds = @('dots')   # record kinds this build must move (the per-dot boxes of item 3)
       sigName = 'CAPPERLEG 9q: the dots keep their frame-101 size after the population' },
