# BAR-Checker
https://github.com/beyond-all-reason/RecoilEngine/discussions/3386

A behaviour-regression gate for [RecoilEngine](https://github.com/beyond-all-reason/RecoilEngine) builds running
[Beyond All Reason](https://github.com/beyond-all-reason/Beyond-All-Reason) (BAR). It runs the unmodified game on fixed
scripted content, records the run's raw outcomes, and compares them, outside the engine, with expected values taken from
a known-good base build. An engine change that keeps behaviour (an optimisation, a refactor, a threading change) must
PASS. A change that alters behaviour must FAIL.

The checker isn't tied to an engine version. `baseline-v3\` holds the expected values for one base build. To check builds
of another engine, take a new baseline from that engine's base build first (see [Baselines](#baselines)).

Not affiliated with, or endorsed by, the Beyond All Reason or RecoilEngine projects.

## The design rule

Putting the checks inside the thing being tested (in-engine instrumentation, tripwires, assertions, probes maintained
alongside the code) was tried first and failed. The check code introduced new faults of its own. Its green signals went
vacuous without anyone noticing (oracles reporting "0 mismatches" while comparing nothing). Every fix added more checkable
surface.

So the checker works from the outside. It runs the unmodified game on fixed scripted content and records only raw
outcomes. The whole verdict comes from comparing those outputs with known-good values held outside the engine. Nothing
inside the run decides, asserts or interprets pass/fail. Missing or short output is itself a FAIL. The pinned files are
frozen and hash-verified, never grown per finding.

If a defect can't be seen in the externally compared outcome of a run, the answer is denser content, a wider recorded
surface, or another compared configuration, never in-run checking logic. Every collector has one acceptance test:
*would a legitimate improvement of the planned kinds trip it?* If it would, the collector is wrong.

A value that is constant in the baseline proves nothing on its own, because a healthy engine and a dead probe look the
same. Every zero-expected term needs a non-zero term beside it in the same compared line.

## What is in this repo

| Path | What |
|---|---|
| `chk3-run.ps1` | The wrapper, where all verdict logic lives. It stages the two pinned Lua files into the game, runs the legs, reads the held frames' captures (OCR through `tools\ocr`), digests the raw records, compares them with the expected values, prints the verdict and restores the install. |
| `chk3_oracle.lua`, `chk3_oracle_ui.lua` | The pinned test scripts: a synced gadget and an unsynced widget. They drive the scripted content and record raw outcomes. Their SHA-256 is checked against `baseline-v3\pins.sha256` before and after every run. |
| `chk3_luaui_config.lua` | The pinned LuaUI config. No stock widgets load, only the UI oracle. |
| `chk3-startscript.txt`, `chk3-startscript-gui3.txt`, `chk3-startscript-h8.txt` | The start scripts for the main game, the player leg (gui3) and the 60% leg (h8). |
| `baseline-v3\` | The expected values: per-leg block digests (`*.digests`), `pins.sha256` and the frozen oracles. The raw streams (~880 MB) are not included. |
| `content\BAR-Bench.sdd\` | The h8 leg's bench mutator, a game archive made for this checker that runs on top of BAR. |
| `tools\h8-load\` | `benchmark_snapshot.original.lua`, the captured game the h8 leg replays, and `make_h8_snapshot.py`, which writes the snapshot h8 stages (22,079 units). |
| `tools\chkai\` | Source and build script for ChkAI, the reading AI on team 0 of the second in-process game: the engine's NullAI plus selection and group reads at fixed frames. |
| `tools\ocr\` | The capture legs' OCR (RapidOCR, pinned in `requirements.txt`) and `setup.ps1`, which creates its venv. |
| `coverage-mapping-vetted.csv` | The coverage map: each coverage obligation, the collector that catches it, and the broken builds that prove it. |
| `coverage-ideas.json` | The coverage idea queue. `broken-builds\next-check.ps1` prints the ideas not yet proven in the CSV. |
| `broken-builds\` | Engine faults the checker must catch, as patch declarations (source only). See [`broken-builds\README.md`](broken-builds/README.md). |
| `docs\runtime-install.md` | How to assemble the game install the checker runs (engine, game, maps, bench content, ChkAI). |

## Requirements

- Windows and PowerShell 7 (`pwsh`). Windows PowerShell 5.1 is not supported.
- A `runtime-install\` folder beside `chk3-run.ps1`. See [`docs\runtime-install.md`](docs/runtime-install.md).
- `tools\ocr\venv`, made once with `pwsh -NoProfile -File tools\ocr\setup.ps1` (Python 3.14 on the PATH). Run it again
  after `tools\ocr\requirements.txt` changes. Without the venv, the OCR answers `ocr-UNAVAILABLE ...` and the capture legs
  FAIL.
- Eleven consecutive UDP ports from `-PortBase` (default 8461).
- Nothing else running from the same install (`PREFLIGHT-BUSY` otherwise). The 60% leg times the sim, so run nothing heavy
  beside a check.

### The legs

A full check starts eleven engine processes:

- **h1, h4 and h32**: the headless game with 1, 4 and 32 worker threads.
- **gui**: the same game in a window. These four also play a second in-process game on Special Creek, with the reading
  AI on team 0.
- **sv**: loads h1's save.
- **hc, c1 and c2**: a two-player host, a client that quits and a client that rejoins.
- **gui2**: a second windowed game with the game's default widgets, captured from outside the process at held frames.
- **h8**: the 60% leg. The bench game with 22,079 units, at the speed that keeps the sim near 60% of each frame's time,
  released after every other leg.
- **gui3**: the player leg, windowed, after gui.

Two windows are open at a time, in the top half of the screen: gui and then gui3 at x 0, gui2 at x 960. A full check took
about 470-480 s wall on the machine the baseline was taken on.

## Running

Full check of the base engine (the reference):

```powershell
pwsh -NoProfile -ExecutionPolicy Bypass -File .\chk3-run.ps1 -Mode check
```

To check a candidate build, put its two executables into `runtime-install\` under their own names and pass those names.
They must run against the DLLs and `base\*.sdz` already in the install.

```powershell
pwsh -NoProfile -ExecutionPolicy Bypass -File .\chk3-run.ps1 -Mode check -HeadlessExe cand-headless.exe -GuiExe cand.exe
```

Quick look: one headless leg, reported as `QUICK (incomplete)`. It never stands for a full pass.

```powershell
pwsh -NoProfile -ExecutionPolicy Bypass -File .\chk3-run.ps1 -Mode quick -HeadlessExe cand-headless.exe
```

| Option | Effect |
|---|---|
| `-CleanOnPass` | Delete the run folder on PASS. |
| `-WorkRoot <dir>` | Put run folders elsewhere (default `runs-v3\`). |
| `-PortBase <n>` | First of the eleven UDP ports. |
| `-TimeoutMinutes <n>` | Leg wait limit (default 12). |
| `-RejoinDelaySeconds <n>` | When the rejoining client starts (default 5). |
| `-PaceAlongside` | Start the 60% leg alongside the other legs instead of after them. |
| `-LegList <legs>` | Run the named legs only. sv needs h1, gui2 needs gui3, and hc / c1 / c2 go together. Reported as a partial check, never a full pass. |
| `-Mode census` | Print the stored baseline's record-kind census. Needs the raw streams, so only works after a local `-Mode baseline`. |
| `-Mode baseline` | Re-pin the expected values from `spring-base*.exe`. A dev-time act: never run it against a candidate. |

### Reading the result

Each leg is compared with its own pinned baseline. Legs that must agree are also compared with each other: h1 with h4,
h32 and gui, and the clients with their host.

```
  h1: PASS - 821 blocks identical
  ...
OVERALL: PASS   [468.6s wall]
```

A FAIL names the first differing block and the record kinds that differ. The run folder keeps every raw stream for
diffing.

| Exit code | Meaning |
|---|---|
| 0 | PASS (also: baseline stored, census printed) |
| 1 | FAIL: a block differs, a leg died, or its output is short |
| 2 | TAMPERED: a pinned Lua file's SHA-256 did not match `pins.sha256` before or after the run. Also a refused `-LegList` |
| 3 | PREFLIGHT-BUSY: an engine process from this install is already running |
| 4 | REFUSED: a sealed-wrapper option was misused, or a pinned Lua file is missing |
| 5 | PREFLIGHT-DIRTY: checker files already present inside `games\BAR.sdd` (a killed run left them: delete them), or an `opengl32.dll` beside the engine |
| 6 | RUN CONDITIONS DO NOT MATCH INTENT: a leg did not run under its configured conditions |

## Baselines

The stored `baseline-v3\` was taken on 9 Nov 2026 with the official CI build of Recoil `2026.07.01-42-gd193afd`
(master, `d193afdea7cf79d9f02fcfe278e8e5deecfdb842`) on Beyond-All-Reason `5c832641781309cfb0628c5ace5adca6cab2c302`.
All eleven legs completed (476.9 s), and the check right after it PASSed on all eleven legs (468.6 s).
[`docs\runtime-install.md`](docs/runtime-install.md) lists every file that install was made from.

For another engine version, put that engine's base build in `runtime-install\` as `spring-base.exe` and
`spring-base-headless.exe` and run `-Mode baseline`, then a control `-Mode check` of the same build, which must PASS. Only
candidates checked against that baseline are meaningful.

The verdict reads only the `*.digests` files and `pins.sha256`. A local `-Mode baseline` also writes the raw streams into
`baseline-v3\` (ignored by git). `-Mode census` and diffing a FAIL against the baseline use them.

`chk3-run.ps1` also accepts `-SealedExpected` / `-SealedPins`, for a compiled wrapper that holds the expected values itself.
A sealed wrapper refuses `-Mode baseline` and `-ExpectedDir`, so whoever runs candidates can't point the comparison at
values they chose.

## What must not change

- The two Lua oracles and `baseline-v3\` belong together. Editing either without re-baselining makes every run TAMPERED or
  FAIL.
- Line endings are part of the pinned hashes: `chk3_oracle.lua` is CRLF, `chk3_oracle_ui.lua` is LF. `.gitattributes`
  checks every file out byte for byte (`* -text`). Don't let an editor or git setting convert them.
- `runtime-install\` stays stock between runs. The wrapper stages the two Lua files in for a run and removes them
  afterwards.
- The start scripts' `GameType` lines and the bench mutator's `depend` line name the game archive the baseline was taken
  on (`Beyond All Reason baseline-5c8326417`). Change them together with the install's `BAR.sdd`, and re-baseline.

## Coverage map

`coverage-mapping-vetted.csv` has 423 rows:

| Column | Holds |
|---|---|
| `Coverage Obligation` | The behaviour that must not change silently. |
| `Mechanism`, `Mechanism Ref` | The collector that records it. The ref points at checker `file:line` (as of the row's date) or at a broken-build case. |
| `Broken Build Evidence` | The cases in `broken-builds\` that show the collector catches the fault. |
| `Rules Checked?` | The design rules above, checked for that collector. |
| `Record Kinds` | The record kinds it moves. |

`Obligation Ref` and `Development Evidence / Notes` record where each row came from in the private development history
(`untrusted_old_notes/`, `v3/`, `handover/`, run folders). Those files are not part of this repo. Placeholders stand in
for local folders:

- `<dev-tree>`: the development checkout.
- `<test-session>`: a separate test checkout some cases were imported from.
- `<sweep-root>`: the regression sweep's work folder.

## Broken builds

[`broken-builds\`](broken-builds/README.md) holds the faults behind the coverage map, as source only, with the engine and
game version they apply to. If you change the checker, confirm that every broken build the CSV lists still fails as
declared. That file explains how.
