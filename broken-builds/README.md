# Broken builds

Each folder is one deliberate engine fault, usually a one-line patch, that the checker must catch. Together they are the
proof behind `coverage-mapping-vetted.csv`: a row's `Mechanism Ref` and `Broken Build Evidence` name the cases that show
its collector sees the fault.

Only the source is here: the patch declarations and their notes. No compiled engines.

## Engine and game version

The patches apply to the engine and game the cases were built and proven on:

- **Engine:** RecoilEngine `75e64c5f2` (`2026.06.06-111-g75e64c5`). The anchors are verbatim text from that source, tabs
  included. They may not apply to another version: `build-one.ps1` and `build-many.ps1` refuse an anchor that doesn't
  occur exactly once.
- **Game:** Beyond-All-Reason `0e2ebf821`, as `games\BAR.sdd` with `modinfo.lua`'s version set to `baseline-0e2ebf821`.
  The development checkout's start scripts named it on their `GameType` line (`chk3-startscript.txt` line 6,
  `chk3-startscript-gui3.txt` line 12), as did the bench mutator's `depend` line
  (`content\BAR-Bench.sdd\modinfo.lua`). This repo's copies name `baseline-5c8326417`, the stored baseline's game. Change
  those three lines to match the `BAR.sdd` you reproduce with.
- **Build:** the CMake tree was configured with the Visual Studio 17 2022 generator, built `RelWithDebInfo`, with
  `AI_EXCLUDE_REGEX=CircuitAI` and `/wd4714` added to `CMAKE_CXX_FLAGS`.

The baseline the cases are judged against is one you take yourself from the unpatched build of that engine (see
[Confirming a checker change](#confirming-a-checker-change)), not the stored `baseline-v3\`.

## Layout the build tools expect

```
<repo>\
  engine-src\     RecoilEngine checkout at 75e64c5f2   (not in git)
  engine-build\   its CMake build tree                 (not in git)
  broken-builds\  this folder
```

The tools use `cmake` from the PATH. Set `CMAKE_EXE` to use another one.

## What a case folder holds

| File | Holds |
|---|---|
| `fault-patch.ps1` | The declaration, a PowerShell hashtable. See the fields below. |
| `origin.json` | Where the fault came from, the pristine source file's SHA-256, and caveats (some cases only). |
| `0-pristine.cpp` / `0-patched.cpp` ... | The anchor and replacement text, for declarations that name them with `findFile` / `replFile`. |
| `*.md` | Notes: `FAILED-ATTEMPT.md` records a patch that did not qualify (the run showed no difference) and what was measured; `readme.md` describes retired cases. |

285 of the 291 folders have a `fault-patch.ps1`. The other six hold only notes on failed or retired attempts that the CSV
cites.

The declaration's fields:

| Field | Meaning |
|---|---|
| `name`, `cluster`, `collector` | The case, the fault class it belongs to, and the collector expected to catch it. |
| `file`, `find`, `repl` | One file's anchor and replacement. |
| `changes` | Instead of `file` / `find` / `repl`: an array of `@{ file; find; repl }` or `@{ file; findFile; replFile }`, applied in order. |
| `target` | `headless` (default), `spring` (the GUI binary, for GUI-only collectors) or `both`. |
| `expectedExit` | The checker's exit code for this build (default 1). `0` marks a documented behaviour-preserving case that must PASS. |
| `expectedKinds` | The record kinds the build must move, from the `kinds:` part of its FAIL line. Empty for a crash case. |
| `needsFullMatrix` | `$true` when the case needs `-Mode check` (cross-leg or GUI-only surfaces) instead of `-Mode quick`. |

Comments in the declarations quote the measurements made when each case was proven. Paths in them are placeholders:
`<dev-tree>` (the development checkout), `<test-session>` (a separate test checkout some cases were imported from) and
`<sweep-root>` (the regression sweep's work folder).

## Building a case

A single-file declaration (`file` / `find` / `repl`):

```powershell
pwsh -File broken-builds\build-one.ps1 -CaseDir broken-builds\<case> -File <rts\...\X.cpp> -Find "<anchor>" -Repl "<replacement>" [-Target spring|both]
```

A declaration with `changes`:

```powershell
pwsh -File broken-builds\build-many.ps1 -CaseDir broken-builds\<case> -Spec broken-builds\<case>\fault-patch.ps1 [-Target spring|both]
```

Each tool backs up and patches the source, builds the target, saves `spring-broken-headless.exe` and/or
`spring-broken.exe` into the case folder, and restores the source. The `.exe` files and the tool's `<file>.orig` backups are
ignored by git.

## Running a case

Copy the case's executable into `runtime-install\`, then:

```powershell
pwsh -File chk3-run.ps1 -Mode quick -HeadlessExe spring-broken-headless.exe
```

Use `-Mode check` when the declaration sets `needsFullMatrix`, and pass `-GuiExe spring-broken.exe` when the GUI binary
carries the fault. Remove the runtime copy afterwards.

`measure.py <control-run-dir> <run-dir> [EventName ...]` compares a run with a control run: per-block-type differing
block counts, synced-stream identity, and per-event line counts.

## Confirming a checker change

If you change the checker (the two oracles, `chk3-run.ps1` or the start scripts), confirm the change doesn't weaken
coverage. Every broken build listed in `coverage-mapping-vetted.csv` must still behave as its `fault-patch.ps1` declares:
exit with its `expectedExit` (1 unless stated) and move its `expectedKinds`.

1. Build each case from its `fault-patch.ps1` against RecoilEngine `75e64c5f2` with Beyond-All-Reason `0e2ebf821`.
2. Take a baseline from the unpatched build with `-Mode baseline`, then run a control `-Mode check`, which must PASS.
3. Run each broken build with `-Mode quick`, or with `-Mode check` where it sets `needsFullMatrix`.

How you schedule those runs is up to your hardware. A machine might only manage one game at a time, for example.
`-LegList` limits a check to the legs a case needs.

A new collector gets its own case or cases: one build per distinct manifestation, each changing the new recorded surface
directly. Put the patch on a path the run actually executes, guard it with `gs->frameNum > 600` where `gs` resolves, and
add the case to the CSV row it proves. `next-check.ps1` prints the next idea in `coverage-ideas.json` that has no row yet
(`-List` for the whole queue).
