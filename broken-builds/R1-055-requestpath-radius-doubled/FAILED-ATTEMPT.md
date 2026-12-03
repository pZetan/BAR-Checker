# R1-055-requestpath-radius-doubled - failed attempt (6 Sep 2026)

Patch (rts/Lua/LuaPathFinder.cpp, LuaPathFinder::RequestPath): `const float radius =
luaL_optfloat(L, 8, 8.0f);` -> `... * 2.0f;` - every unsynced path request is computed with
twice the requested goal radius. Guard-free (no gs in this TU; the only caller on this content
is the widget's own two requests).

Measured: -Mode quick -HeadlessExe spring-broken-headless.exe, runs-v3/20260906-044218-quick
vs control runs-v3/20260906-042117-check:
'QUICK (incomplete): pass-so-far - 1658 blocks identical', exit 0. The 'path' record (node
count and last node of two fixed requests at every GUIPERLEG checkpoint, added for R1-055) was
live: 224 lines, 10 distinct in the baseline census, node counts 12/38 and 31/41/59.

Why inert: the goal radius does not change the node list the path manager returns for these
requests - the last node recorded is the goal point itself (8350/1750 and 8400/3750) and the
node counts are unchanged, so doubling the radius left the recorded surface identical. The
fault was on the request path but not on the recorded surface.

Replaced by R1-055-path-last-node-dropped (LuaPathFinder::PushPathNodes returns one node
fewer), which changes the node count and the last node directly. No executable is kept here.
