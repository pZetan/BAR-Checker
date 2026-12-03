# Assembling `runtime-install\`

The checker runs the game from a `runtime-install\` folder beside `chk3-run.ps1` (or wherever `-Install` points, as an
absolute path). Git ignores it. This page lists what goes in it, and the exact files the stored `baseline-v3\` was taken
with.

The checker isn't tied to these versions. With another engine, run `-Mode baseline` from its base build first (see the
README's Baselines section). The game files, maps, bench content and snapshot below are part of the scripted content,
though: the recorded outcomes depend on them.

```
runtime-install\
  spring.exe, spring-headless.exe, *.dll, base\, AI\, LuaUI\, fonts\ ...   the engine (step 1)
  spring-base.exe, spring-base-headless.exe                                copies for -Mode baseline (step 1)
  games\BAR.sdd\                                                           step 2
  games\BAR-Bench.sdd\                                                     step 3
  rt\benchmark_snapshot.lua                                                step 4
  maps\supreme_isthmus_v1.7.sd7, special_creek_1.0.sd7, project_sd-129_v1.0.sd7   step 5
  AI\Skirmish\ChkAI\0.1\                                                   step 6
```

## 1. Engine

Any RecoilEngine Windows build. The stored baseline used:

- GitHub Actions run 33177302749 ("Build Engine v2", master, head `d193afdea7cf79d9f02fcfe278e8e5deecfdb842`), artifact
  9688190917 `engine-artifacts-amd64-windows-`: 592,618,970 bytes, SHA-256
  `624bb75582543f55f7863742e567ff1b5cced04ac1d769cd85db36a5273508aa`.
- Its inner archive `recoil_2026.07.01-42-gd193afd_amd64-windows.7z`, extracted verbatim (195 files). Both executables
  report `2026.07.01-42-gd193afd master`.

Then copy `spring.exe` to `spring-base.exe` and `spring-headless.exe` to `spring-base-headless.exe`, the names
`-Mode baseline` runs. Keep no `opengl32.dll` beside the engine (`PREFLIGHT-DIRTY` otherwise).

## 2. `games\BAR.sdd`

Beyond-All-Reason at `5c832641781309cfb0628c5ace5adca6cab2c302`, every file except the `.git` store (18,399 files). The
one edit is `modinfo.lua` line 5: set the `$VERSION` placeholder to `baseline-5c8326417`. That is the name the start
scripts' `GameType` lines and the bench mutator's `depend` line load.

## 3. `games\BAR-Bench.sdd`

Copy `content\BAR-Bench.sdd\` from this repo: the h8 leg's mutator, which plays the captured game back on top of BAR.

## 4. `rt\benchmark_snapshot.lua`

The h8 leg's snapshot: the capture (6,079 units) plus 16,000 copies of its own units on their own teams, in three
rounds, 22,079 units in all. Write it with:

```powershell
python tools\h8-load\make_h8_snapshot.py --orig tools\h8-load\benchmark_snapshot.original.lua --out runtime-install\rt\benchmark_snapshot.lua --copies 16000 --offset 48
```

The output must be 22,066,627 bytes with SHA-256 `5e6d84ed09688472b859bee62013109be4cf53c1bbd185e28f638ef5e490fadb`. The
script prints the first 16 hex digits. The original must keep LF line ends; the script refuses CRLF.

## 5. Maps

Three maps from BAR's map mirrors (for example through the engine's `pr-downloader.exe` or the BAR lobby):

| File | Bytes | SHA-256 | Used by |
|---|---|---|---|
| `supreme_isthmus_v1.7.sd7` | 120,990,303 | `bbe9ffcf5dc05f2e7677acff3dac0e09fd69b68c55a59883fbe0187fbed73870` | the main game |
| `special_creek_1.0.sd7` | 229,926,505 | `a52bf7c7e1ca689e651709d76ec040003842c767594aba28ea0ecb050d0e8e25` | the second in-process game |
| `project_sd-129_v1.0.sd7` | 174,384,375 | `b9df0642f98e651dfa6cc4e6d552c116c1893e0bf1049f13cbd9e712ca1c23b0` | h8, the bench game |

## 6. `AI\Skirmish\ChkAI\0.1\`

The reading AI on team 0 of the second in-process game: the engine's NullAI with the checker's `AIExport.c` swapped in.
It is the one compiled file the checker adds to the install.

```powershell
pwsh -File tools\chkai\build-chkai.ps1
```

It builds the `NullAI` CMake target in `engine-build\` from `engine-src\` (a RecoilEngine checkout and its build tree at
the repo root, as for the broken builds) and restores the NullAI source afterwards. It installs `SkirmishAI.dll` with
NullAI's `AIInfo.lua` (renamed `ChkAI`) and `AIOptions.lua`, both taken from `runtime-install\AI\Skirmish\NullAI\0.1\`.
The engine's AI interface (`rts\ExternalAI\Interface`) in that checkout must match the engine you run. For the stored
baseline, the DLL was built from `75e64c5f2`, whose interface is identical to `d193afdea`'s.

## 7. OCR

```powershell
pwsh -NoProfile -File tools\ocr\setup.ps1
```

This creates `tools\ocr\venv` (Python 3.14 on the PATH; about 294 MB with RapidOCR's three model files).

Then run the reference check: `pwsh -NoProfile -ExecutionPolicy Bypass -File .\chk3-run.ps1 -Mode check`.
