# FAILED ATTEMPT - not a retained build (5 Sep 2026)

Case `N2-019-lua-fractional-lessthan-inclusive`, idea N2-019 (Lua language semantics
preserved by an optimised interpreter). No executable is kept; `lvm.cpp.orig` stays as
the record.

## What was patched

`rts\lib\lua\src\lvm.cpp`, luaV_lessthan (lvm.cpp:254), the numeric branch

    return luai_numlt(nvalue(l), nvalue(r));

replaced by a comparison that treats `<` as `<=` whenever the left operand is not an
integer value (guard-free: no frame counter is reachable inside the VM).

## What it measured

-Mode quick -HeadlessExe spring-broken-headless.exe, run runs-v3/20260905-222038-quick vs control
runs-v3/20260905-104634-check: "QUICK (incomplete): pass-so-far - 1654 blocks identical",
exit 0. No stock script branch (BAR gadgets, unit scripts, widgets, or the pinned oracle)
took a different path under the changed comparison during this run, so the fault is inert
on this content. It proves nothing distinct; the idea is carried by
N2-019-lua-table-length-short (a language change the content reacts to at load).
