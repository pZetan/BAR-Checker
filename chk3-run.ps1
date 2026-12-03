# BAR-Checker v3 wrapper — ALL verdict logic lives here.
#
# The run records raw outcomes; this script digests and compares them against
# known-good values. Nothing inside the engine decides anything. See PLAN.md.
#
# Modes:
#   baseline  run the BASE build, store expected block digests
#   check     run a candidate, compare against the stored digests
#   quick     "incomplete-quick-test": one headless leg, never a full green
#
# Lifecycle (PLAN 8): preflight -> stage 2 pinned Lua files into BAR.sdd -> hash ->
# run legs CONCURRENTLY in isolated write dirs -> hash -> delete -> collect ->
# compare. The install receives ONLY the two pinned files and is left stock.

param(
    [ValidateSet('baseline','check','quick','census')] [string] $Mode = 'check',
    [string] $Install     = (Join-Path $PSScriptRoot 'runtime-install'),   # <repo>\runtime-install
    [string] $GuiExe      = 'spring.exe',
    [string] $HeadlessExe = 'spring-headless.exe',
    # 9 Nov 2026 (the operator): 12 minutes (was 10) - h8 runs after every other leg on 22,079 units
    [int]    $TimeoutMinutes = 12,
    [switch] $Sequential,         # diagnosis only; PLAN 5 keeps this available
    [string] $OnlyLeg = '',       # diagnosis only: run a single named leg
    # 4 Oct 2026 (the operator's rulings 71 and 72: the sweep runs each broken build on the legs its vetted row needs):
    # -LegList: -Mode check on the listed legs only (tags separated by commas or spaces, e.g. 'h1,h4,h32'). A leg whose 'after'
    # parent is not listed starts at once; sv needs h1 (it loads the save h1 writes), gui2 needs gui3 (gui2's K18 block
    # holds both windows' samples) and hc, c1, c2 run together - a list that breaks any of them is refused. A leg pair is compared only when both are listed (a skipped pair is named); a listed
    # leg that does not run still fails. Never a full green pass: the run says so.
    [string] $LegList = '',
    # 4 Oct 2026: leave the run folder uncompacted (the sweep worker takes its subset and deletes the folder at once)
    [switch] $NoCompact,
    # Launch schedule for the headless legs relative to gui (see SCHEDULING below):
    #   -1  adaptive: h1 with gui, h4/h32 once gui logs "Game::Load][8]"
    #    0  all legs at once (default - measured fastest with ThreadPinPolicy=0)
    #    N  gui first, every headless leg N seconds later
    # The P3-13 hidden-window restore watch runs through gui's load phase in every mode.
    [ValidateRange(-1, 600)] [int] $HeadlessDelaySeconds = 0,
    # Supplied by the compiled wrapper, which holds these encrypted and hands them
    # over in memory. Nothing is written to disk and baseline-v3 is not read.
    [System.Collections.IDictionary] $SealedExpected = $null,  # tag -> (block -> digest)
    [System.Collections.IDictionary] $SealedPins     = $null,  # pinned file name -> sha256
    # readme.md: "the install returns to stock. No logs, no counters, no other files."
    # The dev tree keeps every run under v3/runs-v3 because that IS the evidence. The
    # shipped wrapper must not: deployed into an install, that would drop ~90 MB of
    # recorded streams into the very directory it promises to leave stock.
    [string] $WorkRoot   = '',    # where run artifacts go; default is the dev tree
    [switch] $CleanOnPass,        # delete them again when the verdict is PASS
    # mutation-gate.ps1 edits the pinned files ON PURPOSE - that is its whole method - so it
    # must be able to say so. Without this the tamper check fires first and the gate scores
    # 12/12 without ever starting an engine: a perfect-looking score measuring nothing.
    # A sealed wrapper refuses it outright (below); it is a dev-tool affordance only.
    [switch] $AllowPinMutation,
    # 2 Oct 2026 (the operator's ruling 44): the 60 % leg's bench alongside the other legs' games instead of after them -
    # the go marker written as soon as the pace leg runs (Release-PaceLeg). 3 Oct 2026 (rulings 60, 62, 64 and 69): THE
    # DEFAULT, once the 60% check held under it (each frame against the time it had): with no extra load
    # (tools/load-variance/logs/20261003-173854) and under the 4-core stress test (-161917) the base engine's 22 runs read at
    # most 1 frame definitely late (2 possibly), every leg PASS; the fault FAIL 54 and 30, the control and the legit
    # stand-in PASS; a check ~228-242 s against ~277-330 s after all the other legs. -PaceAlongside was kept (no effect).
    # 9 Nov 2026 (the operator): after all the other legs is THE DEFAULT again, with h8's load at +16,000 copies
    # (tools\h8-load): alongside, the other legs' end-phase work fell inside h8's window - the base engine read 9, 4, 6, 1
    # and 8 frames definitely late at +7,300, a faster test engine 2-5 at +7,300 and +7,650 - while h8 alone read 0
    # on both; after all the other legs at +16,000 the base engine read 0 and 0, the faster engine 1 and 1, every other leg PASS, a
    # check ~335 s (the faster engine) to ~495 s (the base engine). -PaceAlongside now opts back into the 3 Oct order.
    [switch] $PaceAlongside,
    # The old order (30 Sep 2026), the default again since 9 Nov 2026: the go marker only once every other leg has exited
    # (the leg alone on the machine for its window; the wrapper's wall time then adds h8's whole run after the other legs).
    # -PaceAfterAll is kept (no effect).
    [switch] $PaceAfterAll,
    # WHERE THE EXPECTED VALUES LIVE. Default is baseline-v3, unchanged, so every existing
    # caller behaves exactly as before.
    #
    # THIS EXISTS BECAUSE ITS ABSENCE CAUSED REAL DAMAGE. P4-21 needs the BARb roster
    # re-run to settle five UNCOV verdicts whose cited run is not on disk, and the only
    # way to get a cross-leg comparison is -Mode baseline. With expectedDir hard-coded,
    # that OVERWRITES the real baseline - which is what happened on 30 Aug: a BARb run
    # was started, baseline-v3 was clobbered, and only a hand-made snapshot got it back.
    # An experiment must not be able to destroy the reference it is measured against.
    # A sealed wrapper refuses it for the same reason it refuses -Mode baseline: whoever
    # holds the password must not be able to point the comparison at values they chose.
    [string] $ExpectedDir = '',
    # The four legs take a contiguous block of four ports starting here. Default is the
    # original 8461, so existing callers are unaffected; a concurrent worker passes its
    # own base. See the leg matrix below.
    [int] $PortBase = 8461,
    # 8 Sep 2026: seconds between c1's exit being seen and c2's start (the rejoining client). Default 5, the
    # measured minimum that clears the server's 1 s disconnect window. A larger value moves c2's rejoin frame
    # later; the client leg's records must not depend on it - that is what a check with 10 or 20 proves.
    [double] $RejoinDelaySeconds = 5
)
$ErrorActionPreference = 'Stop'
# 1 Oct 2026 (the operator): a gui leg that crashes shows the engine's own modal box (rts/System/Platform/Win/CrashHandler.cpp:482
# -> Platform/errorhandler.cpp:85-96 -> Platform/Win/MessageBox.cpp:21 ::MessageBox; captions 'Spring: Unhandled exception',
# 'Spring: Fatal Error', 'Spring crashed', 'Recoil: caught content_error(s)' ...) and waits at it until the deadline below
# reaps it after $TimeoutMinutes; the legs that start after it (gui3 after gui, h8 after every other leg) are reaped unrun.
# With $CloseCrashBox the wait loops look once a second for a dialog window (class #32770) owned by a running leg's process
# (Close-CrashBoxes): its caption and text are saved to <tag>-crashbox.txt and WM_CLOSE is posted to it, so the engine
# leaves through its own crash path (Platform/errorhandler.cpp ExitSpringProcess: exit code -1003, EXIT_CODE_CRASHED - the
# code the headless legs already give; infolog.txt flushed by that exit) and the dependents run. The verdict is the same
# FAIL-EXIT; only the wait is shorter. A hang without a box still ends at the deadline. Nothing is killed by this.
# DEVELOPMENT SETTING: $true while the broken builds are re-proved (each box case takes ~4 min instead of 10).
# For a normal run, set it to $false - the normal wait of $TimeoutMinutes. A caller that
# passes -TimeoutMinutes needs no change either way.
# 9 Nov 2026 (the operator): $true in prod as well - the leg waits are longer now (12 min by default),
# so a crash box is closed instead of held to them; the $false setting above no longer applies.
$CloseCrashBox = $true
# 5 Oct 2026 (the operator): every game process this wrapper starts - each leg and the replay of h1's demo - runs at the
# High priority class (System.Diagnostics.ProcessPriorityClass), set right after it starts; the wrapper itself keeps its
# own. The same in the dev tree and in prod (prod had it alone for a while, until the operator asked for
# the same code in both).
$GamePriority = 'High'
function Set-GamePriority($proc) {
    if (-not $GamePriority) { return }
    try { $proc.PriorityClass = [System.Diagnostics.ProcessPriorityClass]::$GamePriority }
    catch { Write-Host ("  game process {0}: priority {1} not set: {2}" -f $proc.Id, $GamePriority, $_.Exception.Message) }
}
if ($Mode -eq 'baseline' -and $null -ne $SealedExpected) {
    Write-Host 'REFUSED: a sealed wrapper cannot take a baseline. Baselining is a dev-time act'
    Write-Host '         against a known-good build; allowing it here would let whoever holds'
    Write-Host '         the password overwrite the expected values from any build at all.'
    exit 4
}
$here        = $PSScriptRoot
# -Install MUST BE ABSOLUTE, and a relative one is silently poisonous rather than merely
# awkward. MEASURED on 30 Aug by passing '..\Old checker code\runtime-install':
#   - the gui leg died at t=0.5s on "Couldn't find font 'fonts/FreeSansBold.otf'" - a file
#     that is present in the install - because WorkingDirectory below is set from $Install
#     and the engine resolves that path relative to it. The load-phase wait then sat out
#     its full 120s cap because the process hung in its own shutdown rather than exiting,
#     so HasExited never became true. Two runs wasted; with an absolute path the same
#     check loads in 13s.
#   - WORSE, AND SILENT: the PREFLIGHT-BUSY guard below tests
#     $_.Path.StartsWith($Install), and a process Path is always absolute. A relative
#     $Install can never match it, so the guard that refuses to start while an engine from
#     THIS install is running becomes vacuous - a green that measured nothing, which is the
#     failure mode this project exists to remove, sitting inside the check that enforces
#     the operator's own process-scope rule.
# Resolved here, once, so neither can happen again. The path need not exist yet for
# GetFullPath, and the preflight below reports a missing install on its own terms.
# IsPathRooted first: Join-Path of two absolute paths yields 'C:\cwd\C:\abs', so an
# already-absolute -Install must be left alone rather than "resolved".
if (-not [IO.Path]::IsPathRooted($Install)) {
    $Install = [IO.Path]::GetFullPath((Join-Path (Get-Location).Path $Install))
}
if ($ExpectedDir -and $null -ne $SealedExpected) {
    Write-Host 'REFUSED: a sealed wrapper cannot be pointed at a different expected set.'
    exit 4
}
# POWERSHELL VARIABLE NAMES ARE CASE-INSENSITIVE, so $expectedDir and the parameter
# $ExpectedDir ARE THE SAME VARIABLE. The first version of this assigned straight to
# $expectedDir and then tested $ExpectedDir to decide whether to print the
# "this is an experiment" banner - by which point the assignment had already set it, so
# the banner fired on EVERY run, including a plain -Mode check with no override at all.
# The path still resolved correctly; the warning was the lie. Capture the override into a
# distinctly-named local FIRST, so the test reads what the caller passed.
$expectedOverride = $ExpectedDir
$expectedDir = if ($expectedOverride) { $expectedOverride } else { Join-Path $here 'baseline-v3' }
if ($expectedOverride) {
    Write-Host ("*** EXPECTED VALUES FROM {0} - NOT the shipped baseline. This run is an" -f $expectedOverride)
    Write-Host '*** experiment, not a check of anything shippable.'
}
$stamp       = Get-Date -Format 'yyyyMMdd-HHmmss'
$outDir      = if ($WorkRoot) { Join-Path $WorkRoot "$stamp-$Mode" }
               else          { Join-Path $here ("runs-v3\$stamp-$Mode") }
$legRoot     = Join-Path $outDir 'legs'
New-Item -ItemType Directory -Force -Path $legRoot | Out-Null
$env:SPRING_NO_CRASH_DIALOG = '1'

# ---------------------------------------------------------------- fast block hashing
# Multi-MB DumpState files make a per-line PowerShell loop too slow; this does the
# block split and SHA-256 in .NET. R4: the ONLY normalisation is dropping header
# lines whose value is provably wall-clock or unsynced-RNG seeded, by exact prefix.
# The C# below is Add-Type'd ONCE per PowerShell session, because a .NET type cannot be
# unloaded from an AppDomain. That is fine for the shipped wrapper (one run, one process)
# and a TRAP for the dev gates, which invoke this script many times inside a SINGLE
# session with `& chk3-run.ps1`. Edit the C# mid-session and the guard below sees the type
# already present, skips Add-Type, and the run silently keeps using the PREVIOUS build of
# the digest logic - so a gate can report DETECTED/PASS from code that is no longer on
# disk. That is the vacuously-green species this project exists to prevent, so it is
# detected rather than trusted: the source is hashed, the hash is compiled INTO the type,
# and a mismatch is a hard stop naming the fix.
#
# Found the hard way: adding NetProjection mid-gate killed run 6 of 18 with
# "does not contain a method named 'NetProjection'" after five runs had already scored.
# The crash was luck - it only crashed because the new code was CALLED. An edit that only
# changed digest behaviour would have scored eighteen injections against stale code and
# reported a clean sheet.
$csrc = @'

using System;
using System.Collections.Generic;
using System.IO;
using System.Security.Cryptography;
using System.Text;

public class ChkDigest {
    // Substituted at Add-Type time with the SHA-256 of this very here-string; see the
    // staleness guard below the closing delimiter. Never edit the placeholder by hand.
    public const string SrcVersion = "CSRC_VERSION_PLACEHOLDER";
    // R4 normalisation set - frozen, exact-prefix, each with a source citation in PLAN 1.12
    // R4 normalisation: EXACT prefixes only, frozen, each provably seeded from
    // wall-clock or unsynced RNG, each with a source citation. Nothing else may be
    // added, and there is no fuzzy tolerance anywhere.
    static readonly string[] Drop = new string[] {
        " syncVer: ",     // differs base-vs-candidate by design; reported as diagnostics
        "  gameID: ",     // GameServer.cpp:2143 seeds gameID.intArray[0] = time(nullptr)
        "grp GameID=",    // BAR game_id.lua re-publishes that same engine gameID as a
                          // GameRulesParam. The startscript CANNOT pin it: the engine's
                          // fixed-GameID path (GameServer.cpp:2167) uses sscanf with
                          // "%hhx" and NO width specifier, so a contiguous 32-char hex
                          // string is consumed by the first conversion, the call returns
                          // 1 instead of 16, generatedGameID stays false and the
                          // time-seeded value is kept. Verified: h1/h4/h32/gui each
                          // produced a different GameID with GAME\GameID set.
        "grp ainame_",    // BAR picks a RANDOM display name per skirmish AI per
                          // process ("mordante" on h1 vs "Setokaiva" on gui, same
                          // NullAI, same startscript). Cosmetic, unsynced-RNG seeded.
    };

    // P2-4: /DumpState blocks are digested as a NAMED-FIELD PROJECTION, not line by line.
    //
    // The dump is a debug artefact with no format stability contract, so hashing it whole
    // meant a renamed label, an added field, a changed float format or a reordered section
    // failed the run with behaviour identical. This keeps only fields that (a) the dump
    // uniquely carries - every other one is reachable through the Lua API, which IS a
    // contract - and (b) are anchored by name, so an unrelated edit elsewhere in the dump
    // cannot move them.
    //
    // Counts from the shipped baseline (h1-dump855-858) confirm each anchor is live:
    // visible 23,290 lines, absWeaponPos/relAimFromPos/relWeaponMuzzlePos 1,560 each,
    // orderTarget->id / physicalState / mapSquare / oldUpdatePos 1,415 each, genState /
    // CobEngine / heightmap / smoothMesh 5 each.
    //
    // NOT sorted, deliberately. Sorting would additionally make the projection invariant
    // to unit iteration order, which is the open question parked in P2-2 pending the
    // same-frame reorder injection. Filtering and sorting are separable and only the
    // filtering is settled, so only the filtering is applied.
    static readonly string[] DumpKeep = new string[] {
        "genState: ",
        "orderTarget->id: ",
        "visible: ",
        "physicalState: ",
        "heading: ",             // 2 Sep 2026 (rows 677/678): the dump writes "heading: N, mapSquare: M" on ONE line, so the old "mapSquare: " anchor matched nothing
        "oldUpdatePos: ",
        "oldSlowUpPos: ",
        "absWeaponPos: ",
        "relAimFromPos: ",
        "relWeaponMuzzlePos: ",
        "CobEngine:",
        "WaitingThreads",
        "SleepingThreads",
        "heightmap checksum",
        "centerNormals checksum", // 2 Sep 2026 (row 678): the dump writes centerNormals/faceNormals, never "normals checksum"
        "faceNormals checksum",
        "smoothMesh checksum",
        "allyteam",              // per-allyteam LOS hashes
        // B-1a, Route B. The six below close the SYNCED-STATE gap measured on 30 Aug:
        // with SYNCCHECK on, every write to a Synced*-typed member chains into the
        // engine sync checksum, and only 3 of the 11 such members were compared.
        // These six cover the other eight - six directly, and aimPos and buildFacing
        // by construction (aimPos is pos+relAimPos; buildFacing is the _pure function
        // GetFacingFromHeading(heading), and heading is already compared).
        // DumpState emits xdir/ydir/zdir for FEATURES as well as units, so one anchor
        // each covers both object classes - required by R2, not a bonus.
        // Recording a value decides nothing and asserts nothing: this is the wider
        // recorded outcome surface RULE 0 prescribes, not in-run checking logic.
        "xdir: ",
        "ydir: ",
        "zdir: ",
        "midPos: ",
        "relMidPos: ",
        "relAimPos: ",
    };

    static bool IsDumpKept(string line) {
        string t = line.TrimStart('\t', ' ');
        for (int i = 0; i < DumpKeep.Length; i++)
            if (t.StartsWith(DumpKeep[i], StringComparison.Ordinal)) return true;
        return false;
    }

    static bool IsOwnLuaMsg(string line) {
        return line.StartsWith("RecvLuaMsg ", StringComparison.Ordinal) && !line.StartsWith("RecvLuaMsg 0 ", StringComparison.Ordinal);
    }
    static bool IsDropped(string line) {
        for (int i = 0; i < Drop.Length; i++) if (line.StartsWith(Drop[i], StringComparison.Ordinal)) return true;
        return false;
    }

    // Record kinds whose lines differ between two raw stream files (multiset difference,
    // R4 drops and the DumpKeep filter applied exactly as the digest does). Returns
    // "kind=count ..." by descending count. Dev-side attribution, never a verdict.
    // R1-078 (6 Sep 2026): the dump projection's block text - the id-anchored kept lines,
    // sorted ordinally, so the digest does not depend on the engine's container order.
    static string BlockText(string key, StringBuilder sb, List<string> dumpLines) {
        if (!key.StartsWith("frame: ", StringComparison.Ordinal)) return sb.ToString();
        dumpLines.Sort(StringComparer.Ordinal);
        var b = new StringBuilder();
        foreach (var l in dumpLines) { b.Append(l); b.Append('\n'); }
        return b.ToString();
    }
    static string IdToken(string line, int start) {
        int end = line.IndexOf(' ', start);
        return (end < 0) ? line.Substring(start) : line.Substring(start, end - start);
    }

    // R1-085 (6 Sep 2026): digest of an ENTIRE dump file - every line that is not R4-dropped,
    // kept and unkept fields alike, in file order. Compared BETWEEN THE RUNS OF ONE BINARY
    // only (the RUNS bucket, never against the baseline): same binary, same container order,
    // so a container reorder cannot part the legs, while any field the named projection does
    // not carry can. Measured 6 Sep 2026 on the control run: byte-identical across
    // h1/h4/h32/gui for both dumps once the gameID line is dropped.
    public static string WholeDigest(string path) {
        using (var sha = SHA256.Create())
        using (var sr = new StreamReader(path, Encoding.UTF8, false, 1 << 20)) {
            var sb = new StringBuilder();
            string line;
            while ((line = sr.ReadLine()) != null) {
                if (IsDropped(line)) continue;
                sb.Append(line); sb.Append('\n');
            }
            return Hex(sha.ComputeHash(Encoding.UTF8.GetBytes(sb.ToString())));
        }
    }

    // 27 Sep 2026: attribution by a sequence diff per block. The line-count form saw neither two UnitUnloaded lines
    // delivered later WITHIN one EV block (B20: an order change the digest fails on) nor a line that shifts between
    // checkpoints (H1's TeamDied): both netted to zero. Each block's line sequence is diffed (Myers, capped at MaxD
    // edits; past the cap the block falls back to its line counts) and the kinds of the deleted and inserted lines
    // are counted. Attribution only; the verdict is the digest comparison's.
    const int MaxD = 1500;
    static List<KeyValuePair<string, List<string>>> ReadBlocks(string path, bool isDump) {
        var blocks = new List<KeyValuePair<string, List<string>>>();
        var seen = new Dictionary<string, int>(StringComparer.Ordinal);
        var cur = new List<string>(); string curKey = "";
        blocks.Add(new KeyValuePair<string, List<string>>(curKey, cur));
        if (!File.Exists(path)) return blocks;
        foreach (var raw in File.ReadLines(path)) {
            string line = raw.TrimEnd('\r');
            bool header = line.StartsWith("#B ", StringComparison.Ordinal) || (isDump && line.StartsWith("frame: ", StringComparison.Ordinal));
            if (header) {
                int occ; seen[line] = occ = seen.TryGetValue(line, out occ) ? occ + 1 : 1;
                curKey = occ == 1 ? line : line + " ##" + occ;
                cur = new List<string>(); blocks.Add(new KeyValuePair<string, List<string>>(curKey, cur));
                continue;
            }
            if (IsDropped(line)) continue;
            if (isDump && !IsDumpKept(line)) continue;
            cur.Add(line);
        }
        return blocks;
    }
    static string KindOf(string line) {
        string t = line.TrimStart(' ', '\t');
        int i = t.IndexOfAny(new[] { ' ', '\t' });
        return (i < 0 ? t : t.Substring(0, i)).TrimEnd(':', ',');
    }
    // Myers' greedy diff: the deleted lines of a and the inserted lines of b, or false past the cap
    static bool DiffLines(List<string> a, List<string> b, List<string> changed) {
        int n = a.Count, m = b.Count, max = n + m;
        if (max == 0) return true;
        var v = new int[2 * max + 3]; int off = max + 1;
        var trace = new List<int[]>();
        int dFound = -1;
        for (int d = 0; d <= max; d++) {
            if (d > MaxD) return false;
            for (int k = -d; k <= d; k += 2) {
                int x;
                if (k == -d || (k != d && v[off + k - 1] < v[off + k + 1])) x = v[off + k + 1]; else x = v[off + k - 1] + 1;
                int y = x - k;
                while (x < n && y < m && string.Equals(a[x], b[y], StringComparison.Ordinal)) { x++; y++; }
                v[off + k] = x;
                if (x >= n && y >= m) { dFound = d; break; }
            }
            var slice = new int[2 * d + 1];
            for (int k = -d; k <= d; k++) slice[k + d] = v[off + k];
            trace.Add(slice);
            if (dFound >= 0) break;
        }
        int cx = n, cy = m;
        for (int d = dFound; d > 0; d--) {
            var vp = trace[d - 1]; int pd = d - 1;
            int k = cx - cy, prevK;
            if (k == -d || (k != d && vp[(k - 1) + pd] < vp[(k + 1) + pd])) prevK = k + 1; else prevK = k - 1;
            int px = vp[prevK + pd], py = px - prevK;
            while (cx > px && cy > py) { cx--; cy--; }
            if (cx == px) changed.Add(b[py]); else changed.Add(a[px]);
            cx = px; cy = py;
        }
        return true;
    }
    public static string MovedKinds(string pathA, string pathB, bool isDump) {
        var kinds = new Dictionary<string, int>(StringComparer.Ordinal);
        Action<string> count = line => {
            string k = KindOf(line);
            if (k.Length == 0) return;
            int n; kinds[k] = kinds.TryGetValue(k, out n) ? n + 1 : 1;
        };
        var ba = ReadBlocks(pathA, isDump); var bb = ReadBlocks(pathB, isDump);
        var mb = new Dictionary<string, List<string>>(StringComparer.Ordinal);
        foreach (var kv in bb) mb[kv.Key] = kv.Value;
        var doneB = new HashSet<string>(StringComparer.Ordinal);
        foreach (var kv in ba) {
            List<string> lb; if (!mb.TryGetValue(kv.Key, out lb)) lb = new List<string>();
            doneB.Add(kv.Key);
            var la = kv.Value;
            if (la.Count == lb.Count) { bool same = true; for (int i = 0; i < la.Count; i++) if (!string.Equals(la[i], lb[i], StringComparison.Ordinal)) { same = false; break; } if (same) continue; }
            var changed = new List<string>();
            if (DiffLines(la, lb, changed)) { foreach (var l in changed) count(l); continue; }
            // past the cap: the block's line counts
            var d = new Dictionary<string, int>(StringComparer.Ordinal);
            foreach (var l in la) { int c; d[l] = d.TryGetValue(l, out c) ? c + 1 : 1; }
            foreach (var l in lb) { int c; d[l] = d.TryGetValue(l, out c) ? c - 1 : -1; }
            foreach (var e in d) { for (int i = 0; i < Math.Abs(e.Value); i++) count(e.Key); }
        }
        foreach (var kv in bb) { if (doneB.Contains(kv.Key)) continue; foreach (var l in kv.Value) count(l); }
        var list = new List<KeyValuePair<string, int>>(kinds);
        list.Sort((x, y) => y.Value != x.Value ? y.Value.CompareTo(x.Value) : string.CompareOrdinal(x.Key, y.Key));
        var sb = new StringBuilder();
        foreach (var kv in list) { if (sb.Length > 0) sb.Append(' '); sb.Append(kv.Key).Append('=').Append(kv.Value); }
        return sb.ToString();
    }

    // Per-kind census over a SET of raw stream files: "kind\tlines\tdistinct" per line, where
    // distinct is the number of distinct whole lines across the UNION of the files.
    // 6 Sep 2026 (Main 1c): this used to run per file and the caller ADDED the per-file
    // distinct counts, so one constant present in two files reported distinct=2 and was never
    // flagged. Note what 'distinct' counts: whole lines, ids included - a record whose only
    // variation is the object id it names still counts as varying, so a clean census is a
    // liveness hint for the kind, never proof that a measured value is live.
    public static string KindCensus(string[] paths) {
        var lines = new Dictionary<string, int>(StringComparer.Ordinal);
        var distinct = new Dictionary<string, HashSet<string>>(StringComparer.Ordinal);
        foreach (var path in paths)
        foreach (var raw in File.ReadLines(path)) {
            string line = raw.TrimEnd('\r');
            if (line.StartsWith("#B ", StringComparison.Ordinal) || line.Length == 0) continue;
            int i = line.IndexOfAny(new[] { ' ', '\t' });
            string k = i < 0 ? line : line.Substring(0, i);
            int n; lines[k] = lines.TryGetValue(k, out n) ? n + 1 : 1;
            HashSet<string> hs; if (!distinct.TryGetValue(k, out hs)) { hs = new HashSet<string>(StringComparer.Ordinal); distinct[k] = hs; }
            hs.Add(line);
        }
        var sb = new StringBuilder();
        foreach (var kv in lines) sb.Append(kv.Key).Append('\t').Append(kv.Value).Append('\t').Append(distinct[kv.Key].Count).Append('\n');
        return sb.ToString();
    }

    // A block starts at a line beginning with one of the markers. Returns
    // key -> sha256hex, in file order, plus the ordered key list.
    public static List<string[]> BlockDigests(string path, string[] markers, bool clientLeg) {
        var outp = new List<string[]>();
        string key = null;
        var sb = new StringBuilder();
        var pre = new StringBuilder();   // P2-9: selected preamble fields
        // R1-078 (6 Sep 2026): dump blocks are digested as an ID-ANCHORED, ORDER-INSENSITIVE
        // multiset - each kept line is prefixed with the object it belongs to (u<id>, f<id>,
        // p<id>, or nothing for section-level lines) and the lines are sorted before hashing.
        // Before this, the projection hashed the kept lines in the engine's container order
        // (DumpState.cpp:433 activeUnits, :648 active feature ids, :673 projectiles), so a
        // behaviour-preserving container reorder with identical values failed the block
        // (P2-2 parked it: "only the filtering is settled"). Same values in a different order
        // now PASS; a wrong value, or a value moved to another object, still FAILs.
        var dumpLines = new List<string>();
        string curObj = "";
        // 6 Sep 2026 (Main 1a): the owner prefix alone lost WHICH piece or weapon of a unit a
        // kept line belonged to - the dump writes one 'visible:' line per named piece and one
        // absWeaponPos / relAimFromPos / relWeaponMuzzlePos line per numbered weapon at four
        // tabs (DumpState.cpp:462-490), so two pieces' flags or two weapons' positions swapped
        // between them sorted to the same multiset. The prefix now carries the piece ordinal
        // and name, or the weapon number, and resets at every three-tab line.
        string curSub = "";
        int pieceIdx = 0;
        // 30 Sep 2026 (C1, review row 99): the 'uhm' / 'uhmt' / 'dgu' lines are no longer deferred here; the oracle reads
        // them once per game at a paused, drained END and the wrapper reduces that raw file (Write-UhmEndStream).
        using (var sha = SHA256.Create())
        using (var sr = new StreamReader(path, Encoding.UTF8, false, 1 << 20)) {
            string line;
            while ((line = sr.ReadLine()) != null) {
                bool isStart = false;
                for (int i = 0; i < markers.Length; i++) {
                    if (line.StartsWith(markers[i], StringComparison.Ordinal)) { isStart = true; break; }
                }
                if (isStart) {
                    if (key != null) outp.Add(new string[] { key, Hex(sha.ComputeHash(Encoding.UTF8.GetBytes(BlockText(key, sb, dumpLines)))) });
                    key = line.Trim();
                    sb.Length = 0; dumpLines.Clear(); curObj = ""; curSub = ""; pieceIdx = 0;
                    continue;
                }
                // P2-9, CORRECTED 30 Aug AFTER INDEPENDENT REVIEW. Only initSeed is compared.
                // P2-9 originally added FOUR things here: mapCheckSum, modCheckSum, initSeed and
                // the math-constant bit patterns. Three are now removed. The grounds matter,
                // because the FIRST set of grounds offered for removing them was also wrong:
                //   NOT removed for failing the ACCEPTANCE TEST, and NOT as a RULE 0 violation.
                //   Both claims were made and both are false. These were raw outcomes printed by
                //   the UNMODIFIED engine and compared EXTERNALLY - the correct side of the coin.
                // REMOVED because they are UNVALIDATED CONSTANT FIELDS. Measured: zero of the 268
                // findings cite them, zero of the injection cases touch them, and they have never
                // been registered in companion-constants.md, whose own rule is that a field with
                // one distinct value must be removed or justified there.
                // The math constants specifically CANNOT DETECT ANYTHING. They are static constexpr
                // floats built from decimal literals in MathConstants.h, and DumpState taps them
                // with reinterpret_cast - no floating-point operation executes in that path at all.
                // All 15 baseline integers were reproduced from the header text alone, with no
                // compiler and no engine. Calling them a "strict-FP canary" was wrong twice over:
                // they cannot move under any FP codegen change, and DEC-1 records that the MSVC
                // branch sets no /fp: flag at all, so this build is not strict-FP either.
                // The two checksums hash GAME CONTENT while the ENGINE is under test, their
                // expected value is not reproducible by rescan (P4-30), and all three times the
                // block ever fired it was environmental - a fresh archive scan and a copied
                // install - never an engine defect.
                // WHY THE CONSTANCY CENSUS NEVER CAUGHT THIS: liveness-report.py iterates blocks(),
                // and the preamble sits BEFORE the first block marker, so all 18 fields were
                // structurally invisible to it. That is failure mode F-A returning through a door
                // the instrument does not look at.
                // initSeed STAYS, but not because it is "an input" - that would be a tautology, the
                // engine echoing back what we wrote. It is kept because DumpState prints
                // gsRNG.GetInitSeed(), the seed the engine ACTUALLY set on the SYNCED generator
                // behind AssureSyncedness(). That is a real engine property and the only compared
                // field that names it directly. It must be registered in companion-constants.md as
                // a justified one-line constant block.
                // NOT collected: syncVer and gameID, which also live here - the version string must
                // not decide the verdict and gameID is time-seeded.
                if (key == null) {
                    if (!IsDropped(line) &&
                        line.StartsWith("initSeed: ", StringComparison.Ordinal)) {
                        pre.Append(line); pre.Append('\n');
                    }
                    continue;
                }
                if (IsDropped(line)) continue;      // R4
                // client legs (8 Sep 2026): RecvLuaMsg lines from the leg's OWN player are dropped. The client's own
                // SendLuaUIMsg travels to the server and back, and whether that round trip completes inside the
                // catch-up is timing (measured: its 20 'uiping' records present in eight cached runs, absent in four
                // cache-less runs; the host's 20, delivered from the packet cache, present in all). Player 0's lines stay.
                if (clientLeg && IsOwnLuaMsg(line)) continue;
                // P2-4: dump blocks (keyed 'frame: N, seed: S') keep only the named
                // dump-only fields; every other stream is compared in full as before.
                if (key.StartsWith("frame: ", StringComparison.Ordinal)) {
                    // R1-078: track the owning object from the dump's own header lines, reset
                    // at every section-level line (one tab), then keep the named fields as
                    // '<owner>|<line>' for the sorted multiset (see BlockText).
                    if (line.StartsWith("\t", StringComparison.Ordinal) && !line.StartsWith("\t\t", StringComparison.Ordinal)) { curObj = ""; curSub = ""; pieceIdx = 0; }
                    else if (line.StartsWith("\t\tunitID: ", StringComparison.Ordinal)) { curObj = "u" + IdToken(line, 10); curSub = ""; pieceIdx = 0; }
                    else if (line.StartsWith("\t\tfeatureID: ", StringComparison.Ordinal)) { curObj = "f" + IdToken(line, 13); curSub = ""; pieceIdx = 0; }
                    else if (line.StartsWith("\t\tprojectileID: ", StringComparison.Ordinal)) { curObj = "p" + IdToken(line, 16); curSub = ""; pieceIdx = 0; }
                    else if (line.StartsWith("\t\t\t", StringComparison.Ordinal) && !line.StartsWith("\t\t\t\t", StringComparison.Ordinal)) curSub = "";
                    else if (line.StartsWith("\t\t\t\tname: ", StringComparison.Ordinal)) { pieceIdx++; curSub = "pc" + pieceIdx + ":" + IdToken(line, 10); }
                    else if (line.StartsWith("\t\t\t\tweaponID: ", StringComparison.Ordinal)) curSub = "w" + IdToken(line, 14);
                    if (!IsDumpKept(line)) continue;
                    dumpLines.Add(curObj + (curSub.Length == 0 ? "" : "/" + curSub) + "|" + line);
                    continue;
                }
                sb.Append(line); sb.Append('\n');
            }
            if (key != null) outp.Add(new string[] { key, Hex(sha.ComputeHash(Encoding.UTF8.GetBytes(BlockText(key, sb, dumpLines)))) });
            // P2-9: emit the collected preamble fields as their own block, and only when
            // the file actually had a preamble worth comparing. Emitting an empty one for
            // every stream would add a block that can never fail - a vacuous green.
            if (pre.Length > 0)
                outp.Add(new string[] { "#B PREAMBLE 0",
                                        Hex(sha.ComputeHash(Encoding.UTF8.GetBytes(pre.ToString()))) });
        }
        return outp;
    }

    // For localisation only: first differing raw line inside one named block.
    public static string FirstDiffLine(string pathA, string pathB, string blockKey, string[] markers, bool clientLeg) {
        var a = BlockLines(pathA, blockKey, markers);
        var b = BlockLines(pathB, blockKey, markers);
        if (clientLeg) { a.RemoveAll(IsOwnLuaMsg); b.RemoveAll(IsOwnLuaMsg); }   // the same filter as the digest
        int n = Math.Min(a.Count, b.Count);
        for (int i = 0; i < n; i++)
            if (!string.Equals(a[i], b[i], StringComparison.Ordinal))
                return "line " + (i + 1) + " of block:"
                     + "\n        expected: " + Clip(a[i])
                     + "\n        got     : " + Clip(b[i]);
        if (a.Count != b.Count) return "block length " + b.Count + " vs expected " + a.Count;
        return "(block identical - digest mismatch came from a dropped header line, which is a bug)";
    }

    static List<string> BlockLines(string path, string blockKey, string[] markers) {
        var res = new List<string>(); bool inBlock = false;
        using (var sr = new StreamReader(path, Encoding.UTF8, false, 1 << 20)) {
            string line;
            while ((line = sr.ReadLine()) != null) {
                bool isStart = false;
                for (int i = 0; i < markers.Length; i++)
                    if (line.StartsWith(markers[i], StringComparison.Ordinal)) { isStart = true; break; }
                if (isStart) { if (inBlock) break; inBlock = (line.Trim() == blockKey); continue; }
                if (inBlock && !IsDropped(line)) res.Add(line);
            }
        }
        return res;
    }

    static string Clip(string s) {
        // a raw record can be multi-KB (a 256-point heightmap row); the console needs
        // the localisation, not the whole line. The full line stays in the artifacts.
        return (s.Length <= 180) ? s : s.Substring(0, 180) + " ...(+" + (s.Length - 180) + " chars)";
    }

    static string Hex(byte[] h) {
        var sb = new StringBuilder(h.Length * 2);
        foreach (var b in h) sb.Append(b.ToString("x2"));
        return sb.ToString();
    }

    // ---- NET view: the engine's own demo (.sdfz), digested per net-message id.
    //
    // The engine writes a demo on every run whether or not this checker exists, so this
    // view adds ZERO wall time and changes nothing about the game. It is the only view
    // that sees the NET path, and it carries two engine-computed checksums that no other
    // view records at all: NETMSG_PATH_CHECKSUM (10) and NETMSG_SYNCRESPONSE (33).
    //
    // R4 normalisation, declared and frozen. Six ids are dropped, and NOT because they
    // looked risky - each was MEASURED to differ between two runs of the SAME build on
    // the same machine:
    //     2  NEWFRAME        payload-free, so a ragged tail cannot be bounded away
    //     9  GAMEID          random per game by construction (see the gameID note above)
    //     20 INTERNAL_SPEED  float sim speed, wall-clock derived
    //     38 PLAYERINFO      cpu usage and ping
    //     49 LOGMSG          log text; carries paths and timings
    //     50 LUAMSG          message count drifts run to run
    // The remaining 18 ids were byte-identical across FOUR runs on every leg. Four, not
    // two: at two samples ids 1 and 2 looked stable on gui and they are not, and that
    // mistake reached a real run as a false FAIL on 'net|#B NETPERLEG 1'. A false FAIL is
    // the worst thing a health-check can do, so an id joins this view only after it has
    // held across four runs of the same build - and an id joins the drop list only after
    // it has been MEASURED to move, never because it looked risky.
    //     61 CLIENTDATA    carries each leg's own config, INCLUDING THE PORT it was given
    //   MEASURED TO MOVE, which is the bar this list sets. Controlled pair, two copied
    //   installs both repointed to their own archive cache, differing only in port block:
    //   the worker on the baseline's ports (8461) passed its control run; the worker on
    //   8471 FAILED on exactly one block of 1655, net|#B NETPERLEG 61. The other worker's
    //   install path also differs from the baseline's and it passed, so the path is
    //   excluded and the port is the variable.
    //   Comparing it pinned the whole checker to one port block, which makes concurrent
    //   runs impossible. It is also self-referential: it asserts our own harness config is
    //   what we ourselves wrote at baseline time, which is not a property of the engine
    //   under test. Zero findings cite it; zero injection cases use it.
    //     52 GAMEDATA      the setup-script readback plus the map and game archive
    //   sha512 digests and the random seed. Dropped 31 Aug on operator direction.
    //   MEASURED TO MOVE migrating the checker to <dev-tree>: a byte-identical
    //   install copy (18,065 BAR.sdd files, every per-file checksum, size and mtime
    //   equal) failed on exactly this block on all four legs. The game-archive digest
    //   the baseline embeds came from a stale ArchiveCache entry that still listed the
    //   v2 oracle files inside BAR.sdd, so the expected value is reproducible only by
    //   trusting that cache, never by rescanning the content - the P4-30 grounds on
    //   which mapCheckSum and modCheckSum left the preamble. It hashes GAME CONTENT and
    //   the harness's own cache state while the ENGINE is under test - the
    //   self-referential species 61 was dropped for. What it carried is held elsewhere:
    //   RANDSEED (8) is the seed, PATH_CHECKSUM (10) and SYNCRESPONSE (33) are the
    //   engine-computed checksums, and the setup script is our own pinned input echoed
    //   back. The four baseline .digests files had their 'net|#B NET 52' line removed
    //   in the same change; a future re-baseline regenerates them without it.
    static readonly int[] NetDrop = new int[] { 2, 9, 20, 38, 49, 50, 52, 61 };

    // Three of the retained ids carry an int32 frame number in their payload, and their
    // ONLY instability was a tail: the gui leg sometimes records one extra message after
    // the sim is done, because shutdown timing is wall-clock. Measured: SYNCRESPONSE came
    // out n=30 on one run and n=31 on the next, and the 30 that both had were byte-
    // identical - so the run is deterministic and only its tail is ragged.
    //
    // Dropping the three ids would have been the easy answer and it would have thrown away
    // the single most valuable thing in this view: SYNCRESPONSE is the engine's own
    // per-frame sync checksum. So the ragged tail is cut off instead, at a declared,
    // frozen bound, applied identically on every leg and every run.
    //
    // The bound must track END_FRAME. It was 1700, chosen when the sim ran to ~1800 - and
    // the comment above still described that run. END_FRAME was 13200 by then (4800 today,
    // chk3_oracle.lua), so the old bound silently excluded frames 1700-13200: 87% of the
    // run was outside this view entirely, leaving it a handful of setup messages plus a
    // thin head of the frame-paced ones. That is a coverage hole created by a constant
    // that was not revisited when the run length changed, not a declared cost.
    //
    // 4700 keeps the same 100-frame tail margin against END_FRAME=4800, for the same
    // reason as before: the gui leg sometimes records one extra frame-paced message after
    // the sim is done, because shutdown timing is wall-clock. Inside the bound the last
    // kept messages are SYNCRESPONSE every 60 (4680), KEYFRAME every 16 (4688),
    // GAME_FRAME_PROGRESS every 150 (4650).
    //
    // NOTE for the NetPerLeg exemption below: the measurement that h1 and gui differ ONLY
    // on CLIENTDATA was taken at the OLD bound. It has to be re-measured at this one
    // before ids 1 and 77 can be moved out of the per-leg bucket.
    const int NetFrameBound = 4700;

    // Byte offset of that int32 within the payload, from NetMessageTypes.h:
    //    1  KEYFRAME             int32 framenum                                  -> 1
    //   33  SYNCRESPONSE         uint8 playerNum, int32 frameNum, uint32 checksum -> 2
    //   77  GAME_FRAME_PROGRESS  int32 frameNum                                  -> 1
    // Verified by reading them out: 0,60,120,... / 0,150,300,... / multiples of 16.
    static int NetFrameOffset(int id) {
        if (id == 1)  return 1;
        if (id == 33) return 2;
        if (id == 77) return 1;
        return -1;
    }

    // Of those 19, four differ BETWEEN legs for declared reasons, so they are emitted as
    // NETPERLEG and the leg-agreement collector skips them. That bucket already existed
    // with one justification (they exist to prove the leg matrix is live); these four are
    // a SECOND justification and it is written down rather than smuggled in:
    //   1 KEYFRAME, 33 SYNCRESPONSE, 77 GAME_FRAME_PROGRESS  are frame-paced, so gui and
    //     the headless legs disagree on them even after the bound above; they are compared
    //     per-leg against baseline and skipped for leg agreement;
    //   61 CLIENTDATA  carries each leg's own config, so it differs by construction.
    // Consequence worth stating: the h1/h4/h32 agreement on 33 SYNCRESPONSE is real and
    // is NOT collected, because leg agreement here is pairwise from h1 and h1/gui would
    // fail. That is a check left on the table, not one being claimed.
    // Net effect: 17 blocks per leg, 14 of them also compared across legs.
    static readonly int[] NetPerLeg = new int[] { 1, 33, 61, 77 };

    static string NetName(int id) {
        switch (id) {
            case 1:  return "KEYFRAME";        case 4:  return "STARTPLAYING";
            case 5:  return "SETPLAYERNUM";    case 6:  return "PLAYERNAME";
            case 7:  return "CHAT";            case 8:  return "RANDSEED";
            case 10: return "PATH_CHECKSUM";   case 13: return "PAUSE";
            case 19: return "USER_SPEED";      case 29: return "PLAYERSTAT";
            case 30: return "GAMEOVER";        case 33: return "SYNCRESPONSE";
            case 35: return "SYSTEMMSG";       case 36: return "STARTPOS";
            case 51: return "TEAM";            case 52: return "GAMEDATA";
            case 61: return "CLIENTDATA";      case 71: return "AI_STATE_CHANGED";
            case 77: return "GAME_FRAME_PROGRESS";
        }
        return "id" + id.ToString();
    }

    // Layout is demofile.h: magic[16], version, headerSize, versionString[256],
    // gameID[16], unixTime(8), scriptSize, demoStreamSize. So headerSize is at 20,
    // scriptSize at 304, demoStreamSize at 308. Then the stream is repeated
    // { float modGameTime; uint32 length; byte payload[length] } - and modGameTime is
    // wall-clock derived, so it is never read.
    // P2-1: the version string decided the verdict in three places.
    //
    // Measured: NET 35 carries " -> Version: 2026.06.06-111-g75e64c5 HEAD [Windows 64-bit
    // (native)]" and NETPERLEG 61 decompresses to the leg config, a blank line, then the
    // version, "msvc++ version 1944", "msvc-194435228", "TBA Insider Update (build
    // 28000)" and the arch. So the second one failed on a compiler update or a Windows
    // update of this machine, and both failed on ANY candidate built from other source.
    //
    // It never fired because every candidate ever run was built from the SAME COMMIT -
    // git describe returns the identical string for a dirty tree, so the 18 injection
    // builds and the recompile-determinism run all carried the baseline version. Those
    // passes are not evidence about this.
    //
    // Returns null to drop a message entirely, otherwise the bytes to hash.
    static byte[] NetScrub(int id, byte[] d, int off, int ln) {
        if (id == 29) {
            // PLAYERSTAT. Its payload is PlayerStatistics, which carries mousePixels
            // ("how many pixels the mouse has traversed in total"), mouseClicks and
            // keyPresses - PlayerStatistics.h:18-21. On the gui leg those read the REAL
            // MOUSE, so the value is a function of what the operator's hands did during
            // the run, not of the engine. MEASURED: three headless legs byte-identical,
            // gui differing between two runs of the SAME build
            // (878649ff8db0ded11ce4eef2 vs 50b333add974fd9eba3d2c04).
            //
            // It fails Repeatable outright, exactly as widget:SelectionChanged did
            // (P2-14), and no projection of a mouse position can be made repeatable.
            //
            // WHY EMPTY RATHER THAN null. Returning null drops the message from the
            // COUNT as well, and the count is a real detector: a candidate that stops
            // sending PLAYERSTAT, or sends it twice, changes n. An empty payload keeps
            // 'PLAYERSTAT n=1' compared and discards only the operator-dependent bytes.
            // Dropping the whole id would have been easier and would have thrown away
            // coverage that is not at fault, which is the trade NetDrop makes only when
            // there is nothing worth keeping.
            //
            // NEWLY REACHABLE, not newly broken: PLAYERSTAT is sent at game end, past
            // the old NetFrameBound of 1700, so widening the bound to 4700 (P2-8) is
            // what admitted it. Every coverage increase can admit a nondeterministic
            // term, and this is the first one that did.
            return new byte[0];
        }
        if (id == 35 && ln > 4) {
            // SYSTEMMSG: [id][len:2][playerNum][text]. The version is its own message.
            string t = Encoding.ASCII.GetString(d, off + 4, ln - 4);
            if (t.StartsWith(" -> Version:", StringComparison.Ordinal)) return null;
            // client pair (7 Sep 2026): the server sends " -> Address: [::1]:<port>" to its local client
            // only (GameServer.cpp:2954 Message(.., false)); the port is the client's ephemeral source
            // port, different on every run (measured 64280 / 56022). Absent on single-player legs.
            if (t.StartsWith(" -> Address:", StringComparison.Ordinal)) return null;
        }
        if (id == 61 && ln > 6) {
            // CLIENTDATA: [id][len:2][?][zlib]. Skip the 2-byte zlib header, inflate,
            // keep everything before the first blank line - that is the config readback.
            try {
                using (MemoryStream cin = new MemoryStream(d, off + 6, ln - 6))
                using (System.IO.Compression.DeflateStream ds =
                           new System.IO.Compression.DeflateStream(
                               cin, System.IO.Compression.CompressionMode.Decompress))
                using (MemoryStream outp = new MemoryStream()) {
                    byte[] b = new byte[4096]; int n;
                    while ((n = ds.Read(b, 0, b.Length)) > 0) outp.Write(b, 0, n);
                    string all = Encoding.ASCII.GetString(outp.ToArray()).Replace("\r\n", "\n");
                    int cut = all.IndexOf("\n\n", StringComparison.Ordinal);
                    if (cut < 0) cut = all.Length;
                    return Encoding.ASCII.GetBytes(all.Substring(0, cut));
                }
            } catch {
                // Never silently drop: a constant marker keeps the block present and makes
                // an undecodable payload a LOUD digest change, not a vacuous green.
                return Encoding.ASCII.GetBytes("CLIENTDATA-UNDECODABLE");
            }
        }
        byte[] raw = new byte[ln];
        Array.Copy(d, off, raw, 0, ln);
        return raw;
    }

    // client pair (7 Sep 2026, run 21): frameBound is NetFrameBound (4700) for every leg that runs to
    // END and 230 for c1, which quits at f=330 - the same 100-frame margin rule: the host's echo for
    // frame 300 reached c1 before its quit in one run and not in the other (n=5 vs 6).
    public static string NetProjection(string sdfz, bool perPlayer, int frameBound, bool clientLeg) {
        byte[] d;
        using (FileStream fs = File.OpenRead(sdfz))
        using (System.IO.Compression.GZipStream gz =
                   new System.IO.Compression.GZipStream(fs, System.IO.Compression.CompressionMode.Decompress))
        using (MemoryStream ms = new MemoryStream()) {
            byte[] buf = new byte[65536]; int r;
            while ((r = gz.Read(buf, 0, buf.Length)) > 0) ms.Write(buf, 0, r);
            d = ms.ToArray();
        }
        if (d.Length < 312) return "";
        int headerSize = BitConverter.ToInt32(d, 20);
        int scriptSize = BitConverter.ToInt32(d, 304);
        int streamSize = BitConverter.ToInt32(d, 308);
        if (headerSize < 0 || scriptSize < 0 || streamSize < 0) return "";
        long off = (long)headerSize + scriptSize;
        long end = off + streamSize;
        SortedDictionary<int, MemoryStream> acc = new SortedDictionary<int, MemoryStream>();
        SortedDictionary<int, int> cnt = new SortedDictionary<int, int>();
        // R1-078 (6 Sep 2026): the SYNCRESPONSE message stream as a record - (playerNum,
        // frameNum) of every kept id-33 packet, in the order the demo holds them. See the
        // '#B NETSEQ 33' note below for the ordering rule and its evidence.
        List<string> seq33 = new List<string>();
        // client pair (7 Sep 2026): a host with TWO clients rebroadcasts each player's id-33
        // responses in arrival order, so the two players' packets interleave by timing. With
        // perPlayer the payloads and the 'syncecho' lines are kept PER PLAYER ('... 33 p<n>'
        // blocks): each player's own stream is still a FIFO in frame order, so within one player
        // the ordering rule below holds unchanged. Only the legs the wrapper marks 'multi' use it;
        // the single-player legs' digests are byte-identical to before. ONLY PLAYER 0 (the host's
        // own responses) is digested: measured 7 Sep 2026 (runs-v3/20260907-082824-baseline vs
        // 083116-check), the second client's echoes are net-timed by construction - the rejoining
        // client quits at END before its last responses are acknowledged (hc's demo held 219 vs 221
        // of them) and, catching up, it reads its own echoes behind the queued frames (its demo held
        // 170 vs 182). The server itself never sync-checks a client more than SYNCCHECK_TIMEOUT
        // (300) frames behind (GameServer.cpp:1365 outstandingSyncFrames), so the client's checksums
        // carry no verdict there either; the convergence arm is Compare-Legs on the synced records.
        SortedDictionary<int, MemoryStream> accP = new SortedDictionary<int, MemoryStream>();
        SortedDictionary<int, int> cntP = new SortedDictionary<int, int>();
        SortedDictionary<int, List<string>> seqP = new SortedDictionary<int, List<string>>();
        // client pair (7 Sep 2026, run 20): on a 'multi' leg the two clients finish loading in a
        // net-timed order, so their PLAYERNAME (6), PATH_CHECKSUM (10) and 'finished loading'
        // SYSTEMMSG (35) packets interleave differently run to run (decoded from the demos: the same
        // payloads, swapped). Every non-33 bucket of a multi leg is therefore ORDER-INSENSITIVE: the
        // payloads are sorted (hex, ordinal) before hashing, so a packet never sent, sent twice or
        // changed still changes the digest, while the two clients' interleaving cannot. The
        // single-player legs keep the demo order.
        SortedDictionary<int, List<byte[]>> accL = new SortedDictionary<int, List<byte[]>>();
        // 6 Sep 2026 (Main 1b): STRUCTURE is checked here, VALUES are not. A SYNCRESPONSE is
        // exactly 10 bytes ([33][playerNum:1][frameNum:4][checksum:4], BaseNetProtocol.cpp
        // SendSyncResponse); a shorter chunk used to yield the same 'syncecho' line as a whole
        // one, so a recorder that dropped the checksum bytes was invisible to this record. Now
        // every id-33 chunk of another length writes a 'syncmalformed' line, a chunk whose
        // length runs past the declared stream end writes a 'netmalformed' line and ENDS the
        // parse (the next boundary is unknowable, so nothing after it is guessed), a stream
        // end beyond the file and a ragged tail are marked too. Every marker line is in the
        // compared '#B NETSEQ 33' block, so it fails the block against the baseline; the
        // parse never stops silently.
        int chunkIdx = 0; int idx33 = 0;
        // 1 Oct 2026: the demo's own frame as the walk goes (KEYFRAME sets it, NEWFRAME advances it) - on a client leg a
        // message without a frame stamp is kept only while this is within the bound. A client suspended inside its quit
        // window catches up past its quit frame (the variance run's third check, runs-v3/20261001-065817-check: c1 ran
        // 330 -> 360 and the host's AI kill at 360 reached its demo as two AI_STATE_CHANGED, counted n=6 against 4).
        int walkFrame = -1;
        if (end > d.Length) { seq33.Add("netmalformed stream-end " + end + " beyond-file " + d.Length); end = d.Length; }
        while (off + 8 <= end) {
            int ln = BitConverter.ToInt32(d, (int)off + 4);
            if (ln <= 0 || off + 8 + ln > end) { seq33.Add("netmalformed chunk " + chunkIdx + " off " + off + " len " + ln); off = -1; break; }
            off += 8;
            chunkIdx++;
            int id = d[(int)off];
            if (id == 1 && ln >= 5) walkFrame = BitConverter.ToInt32(d, (int)off + 1); else if (id == 2) walkFrame++;
            if (id == 33 && ln != 10) {
                // the in-window test needs the frame; a chunk too short to hold one is reported regardless
                bool inWindow = (ln < 6) || (BitConverter.ToInt32(d, (int)off + 2) <= frameBound);
                if (inWindow) { seq33.Add("syncmalformed " + idx33 + " len " + ln); idx33++; }
            }
            bool keep = Array.IndexOf(NetDrop, id) < 0;
            // client pair (7 Sep 2026, END 4800): a rejoined client's own game-over echo - its PLAYERSTAT
            // (29, playerNum at byte 1) and the GAMEOVER (30, playerNum at byte 2 after the size byte) the
            // server rebroadcasts when that client's catch-up reaches its GameOver - lands at the server's
            // current position, a wall-clock race against the client's END (measured: present in one run's
            // c2 demo and not the other's at END 4800; around host frame 6300-6700 at END 13200). On the
            // 'multi' legs only the host's own (player 0) are digested, as for the sync responses above.
            if (keep && perPlayer && id == 29 && ln >= 2 && d[(int)off + 1] != 0) keep = false;
            if (keep && perPlayer && id == 30 && ln >= 3 && d[(int)off + 2] != 0) keep = false;
            // client legs (8 Sep 2026): a progress notice (77) never belongs in a client's demo. On a non-host
            // client the peek loop (NetCommands.cpp:186 -> GetNumQueuedSimFrameMessages, :141) processes and
            // deletes it before the consuming loop that writes the demo (NetProtocol.cpp:140); the engine's own
            // handler for one that gets through says it is the host player's case (NetCommands.cpp:1568). One
            // that leaks on a client arrived between the two loops of a tick. Measured: absent in eight cached
            // runs (rejoin f=941-1020), one per run with a different frame in four cache-less runs (f=1235-1428).
            // The host player records every notice (h1: 32 of 32, identical in dev and prod) - that is where
            // the mechanism is proven.
            if (keep && clientLeg && id == 77) keep = false;
            if (keep) {
                int fo = NetFrameOffset(id);
                // Past the bound is the ragged tail; short payload means it is not the
                // message this offset was derived for, so it is not silently trusted.
                if (fo >= 0) keep = (ln >= fo + 4) && (BitConverter.ToInt32(d, (int)off + fo) <= frameBound);
                else if (clientLeg) keep = (walkFrame <= frameBound);   // 1 Oct 2026: see walkFrame
            }
            if (keep) {
                byte[] payload = NetScrub(id, d, (int)off, ln);
                // 19 Nov 2026 (the operator; h8 FAILs on '#B NET 35', SYSTEMMSG n=4 against the baseline's
                // 3): the server's bandwidth-limit warning leaves EVERY leg's record - the rule of the 25 Sep 2026 filter in
                // the multi legs' loop below (that line stays; it no longer sees one), applied here before the buckets so
                // the single-player legs take it too. Whether it is sent is decided by the server's wall clock: the link's
                // usage drains per 100 ms of spring_gettime() (GameServer.cpp:1996-1998, 2071-2072) and the warning goes
                // out on a pass that crosses the peak (:2125-2129); every leg runs that limiter (h8 with its own Link
                // keys, the others with the engine's defaults). Measured: 10 h8 FAILs, 22 Oct - 18 Nov 2026,
                // each with one '[f=-000001] Warning: Bandwidth limit was reached for ChkRunner [packets delayed, <n>
                // sent]' (n 136-614); none in 233 passing h8 runs since 9 Nov 2026. Every other payload stays.
                if (payload != null && id == 35 && System.Text.Encoding.ASCII.GetString(payload).IndexOf("Bandwidth limit was reached", StringComparison.Ordinal) >= 0) payload = null;
                if (payload != null) {
                    if (perPlayer && id == 33 && ln == 10) {
                        int pn0 = d[(int)off + 1];
                        if (pn0 == 0) {
                            if (!accP.ContainsKey(pn0)) { accP[pn0] = new MemoryStream(); cntP[pn0] = 0; }
                            accP[pn0].Write(payload, 0, payload.Length);
                            cntP[pn0] = cntP[pn0] + 1;
                        }
                    } else if (perPlayer) {
                        if (!accL.ContainsKey(id)) { accL[id] = new List<byte[]>(); }
                        accL[id].Add(payload);
                    } else {
                        if (!acc.ContainsKey(id)) { acc[id] = new MemoryStream(); cnt[id] = 0; }
                        acc[id].Write(payload, 0, payload.Length);
                        cnt[id] = cnt[id] + 1;
                    }
                    // SYNCRESPONSE payload: [33][playerNum:1][frameNum:4][checksum:4]
                    if (id == 33 && ln == 10) {
                        int pn = d[(int)off + 1]; int fr = BitConverter.ToInt32(d, (int)off + 2);
                        if (perPlayer) {
                            if (pn == 0) {
                                if (!seqP.ContainsKey(pn)) { seqP[pn] = new List<string>(); }
                                seqP[pn].Add("syncecho " + seqP[pn].Count.ToString() + " " + pn.ToString() + " " + fr.ToString());
                            }
                        } else {
                            seq33.Add("syncecho " + idx33.ToString() + " " + pn.ToString() + " " + fr.ToString()); idx33++;
                        }
                    }
                }
            }
            off += ln;
        }
        if (off >= 0 && off != end) seq33.Add("netmalformed tail " + (end - off) + " bytes after chunk " + chunkIdx);
        // multi legs: the order-insensitive buckets (see accL above)
        foreach (KeyValuePair<int, List<byte[]>> kv in accL) {
            List<string> hx = new List<string>();
            foreach (byte[] b in kv.Value) {
                // 25 Sep 2026 (pin b18f's paused check): the server's bandwidth-limit warning to a client (GameServer.cpp:
                // 2125-2129, a private SYSTEMMSG "Warning: Bandwidth limit was reached for <name> [packets delayed, <n>
                // sent]", sent once per crossing of the link's per-interval budget). For the rejoining client's
                // packet-cache burst the crossing is decided by wall-clock pacing (one paused check of fourteen: n=6
                // against 5, the demos decoded), so this payload leaves the set; every other payload stays.
                if (kv.Key == 35 && System.Text.Encoding.ASCII.GetString(b).IndexOf("Bandwidth limit was reached", StringComparison.Ordinal) >= 0) continue;
                hx.Add(BitConverter.ToString(b));
            }
            hx.Sort(StringComparer.Ordinal);
            // client legs (8 Sep 2026): PLAYERNAME (6) and PATH_CHECKSUM (10) are digested as the SET of distinct
            // payloads - each message's existence and content. The host's and c1's copies arrive from the
            // packet cache every time; whether the client's OWN copy is relayed back into its stream is decided
            // by timing (measured: n=3 in eight cached runs, n=2 in four cache-less runs, the same payloads).
            // A message never sent, or sent with another payload, still changes the digest; n is the distinct count.
            // multi legs (8 Sep 2026, found by a check with the rejoin delayed to 20 s): the host's demo ends when
            // hc quits on the rejoined client's exit, and whether the server's 'left the game' SYSTEMMSG (35) and
            // PLAYERLEFT (39) for that exit land before hc's own quit is wall-clock (game time ~717 s, far past END;
            // present at 5 s and 10 s, absent at 20 s). c1's departure carries the same text and the same
            // PLAYERLEFT bytes (player 1, intended quit), so as a set of distinct payloads the record is the same
            // either way; a departure never reported, or reported with another reason, still changes it.
            if (clientLeg && (kv.Key == 6 || kv.Key == 10) || perPlayer && (kv.Key == 35 || kv.Key == 39)) {
                List<string> dd = new List<string>();
                foreach (string h2 in hx) if (dd.Count == 0 || !string.Equals(dd[dd.Count - 1], h2, StringComparison.Ordinal)) dd.Add(h2);
                hx = dd;
            }
            MemoryStream ms2 = new MemoryStream();
            foreach (string h2 in hx) { byte[] bb = Encoding.ASCII.GetBytes(h2); ms2.Write(bb, 0, bb.Length); ms2.WriteByte(10); }
            acc[kv.Key] = ms2; cnt[kv.Key] = hx.Count;
        }
        StringBuilder sb = new StringBuilder();
        using (SHA256 sha = SHA256.Create()) {
            foreach (KeyValuePair<int, MemoryStream> kv in acc) {
                // R1-078 (6 Sep 2026): id 33 SYNCRESPONSE is compared per-leg against the baseline
                // in '#B NETPERLEG 33' (the block every retained declaration names) AND between
                // the four runs of one binary in '#B RUNSNET 33' (Compare-Legs, gui included;
                // Compare-ToExpected skips '#B RUNS' keys). The per-leg block hashes the engine's
                // running checksum of the SEQUENCE of instrumented synced writes (SyncChecker.cpp
                // CSyncChecker::Sync, chained LiteHash), so against an old build it also fails a
                // same-values reorder of those writes; its replacement is the raw records of what
                // the checksum covers ('ori' / 'fori' in chk3_oracle.lua, '#B NETSEQ 33' below),
                // and the per-leg block is retired only once every retained declaration that named
                // it has been re-measured against those records.
                string bucket = Array.IndexOf(NetPerLeg, kv.Key) >= 0 ? "NETPERLEG" : "NET";
                byte[] h = sha.ComputeHash(kv.Value.ToArray());
                sb.Append("#B ").Append(bucket).Append(" ").Append(kv.Key).Append((char)10);
                sb.Append(NetName(kv.Key)).Append(" n=").Append(cnt[kv.Key]).Append(" ");
                for (int i = 0; i < 12; i++) sb.Append(h[i].ToString("x2"));
                sb.Append((char)10);
                if (kv.Key == 33) {
                    // the between-runs bonus: the same line under a RUNS key
                    sb.Append("#B RUNSNET 33").Append((char)10);
                    sb.Append(NetName(kv.Key)).Append(" n=").Append(cnt[kv.Key]).Append(" ");
                    for (int i = 0; i < 12; i++) sb.Append(h[i].ToString("x2"));
                    sb.Append((char)10);
                }
            }
            // client pair (7 Sep 2026): the per-player id-33 blocks of a 'multi' leg
            foreach (KeyValuePair<int, MemoryStream> kv in accP) {
                byte[] h = sha.ComputeHash(kv.Value.ToArray());
                string hx = ""; for (int i = 0; i < 12; i++) hx += h[i].ToString("x2");
                sb.Append("#B NETPERLEG 33 p").Append(kv.Key).Append((char)10);
                sb.Append("SYNCRESPONSE n=").Append(cntP[kv.Key]).Append(" ").Append(hx).Append((char)10);
                sb.Append("#B RUNSNET 33 p").Append(kv.Key).Append((char)10);
                sb.Append("SYNCRESPONSE n=").Append(cntP[kv.Key]).Append(" ").Append(hx).Append((char)10);
            }
        }
        // R1-078 (6 Sep 2026): '#B NETSEQ 33' - the SYNCRESPONSE message stream itself, one line
        // per kept id-33 packet, 'syncecho <index> <playerNum> <frameNum>', in demo order, plus
        // the 'syncmalformed' / 'netmalformed' marker lines described at the parse loop. It
        // replaces the count-and-hash line for the STREAM questions (a packet never recorded,
        // recorded twice, one missing plus one duplicated with the count unchanged, a recorder
        // that stops) without carrying the checksum bytes. ORDERING RULE, from source: the one
        // client sends one response per simulated frame in frame order (NetCommands.cpp:624,
        // inside the NETMSG_NEWFRAME case after SimFrame()); the server drains each player's link
        // in arrival order (GameServer.cpp:2025 ServerReadNet) and rebroadcasts every response
        // whose frame is a multiple of syncResponseEchoInterval = 60 (GameServer.cpp:1375-1376);
        // Broadcast hands the packet to every player link in order (GameServer.cpp:552) and the
        // client's demo recorder writes what its link delivers, in delivery order
        // (NetProtocol.cpp:140 CNetProtocol::GetData -> SaveToDemo). Every hop is a FIFO, so the
        // recorded order IS the rebroadcast order, and with NumPlayers = 1 that is ascending
        // frame order 0, 60, ..., 4680 for player 0. The lines are NOT sorted: a reordered
        // stream is a changed stream. Compared per-leg against the baseline and across legs
        // (the stored baselines held identical id-33 lines on all four legs). Always emitted,
        // so an absent stream is an empty block that differs, never a vacuous pass.
        sb.Append("#B NETSEQ 33").Append((char)10);
        for (int i = 0; i < seq33.Count; i++) sb.Append(seq33[i]).Append((char)10);
        // client pair (7 Sep 2026): one '#B NETSEQ 33 p<n>' block per player of a 'multi' leg; the
        // common block above then holds only the marker lines.
        foreach (KeyValuePair<int, List<string>> kv in seqP) {
            sb.Append("#B NETSEQ 33 p").Append(kv.Key).Append((char)10);
            for (int i = 0; i < kv.Value.Count; i++) sb.Append(kv.Value[i]).Append((char)10);
        }
        return sb.ToString();
    }
}
'@
$csrcVer = [BitConverter]::ToString(
    [System.Security.Cryptography.SHA256]::Create().ComputeHash(
        [Text.Encoding]::UTF8.GetBytes($csrc))).Replace('-','').Substring(0,12)
if (-not ('ChkDigest' -as [type])) {
    Add-Type -TypeDefinition ($csrc -replace 'CSRC_VERSION_PLACEHOLDER', $csrcVer)
}
if ([ChkDigest]::SrcVersion -ne $csrcVer) {
    throw ("STALE ChkDigest: this PowerShell session compiled $([ChkDigest]::SrcVersion) but " +
           "chk3-run.ps1 on disk is $csrcVer. A .NET type cannot be reloaded in-process, so " +
           "every digest from here would come from the OLD code. Start a fresh PowerShell " +
           "session (the dev gates invoke this script repeatedly inside one).")
}

# Census of the stored baseline (h1 and gui streams): every record kind the two oracle files declare (the
# first token of a put/out/rec/recp/recn write) with its line count and distinct-line
# count. A kind at zero lines or a single constant value records nothing the comparison
# 1 Oct 2026: the run folder compacted in place when the run is over (NTFS file compression, compact.exe /EXE:XPRESS16K
# - MEASURED on one 1.17 GB run folder: XPRESS8K 2.4 to 1 in 3 s, XPRESS16K 2.6 to 1 in 2 s, LZX 3.1 to 1 in 22 s; the
# operator compacted the older folders by hand with XPRESS8K). Nothing of the records changes; a folder the run deletes
# (-CleanOnPass) is not compacted. Synchronous: it belongs to the admitted command, never to the next one's time.
function Compact-RunDir([string]$dir) {
    if ($NoCompact) { return }   # 4 Oct 2026: -NoCompact (the sweep deletes the folder)
    if (-not (Test-Path -LiteralPath $dir)) { return }
    $exe = Join-Path $env:SystemRoot 'System32\compact.exe'
    if (-not (Test-Path -LiteralPath $exe)) { return }
    $sw = [Diagnostics.Stopwatch]::StartNew()
    try { & $exe /C /S:"$dir" /A /I /Q /EXE:XPRESS16K 2>&1 | Out-Null } catch { Write-Host "  run folder not compacted: $($_.Exception.Message)"; return }
    Write-Host ('  run folder compacted (XPRESS16K, {0:0.0} s)' -f $sw.Elapsed.TotalSeconds)
}
# can use - decide whether that is expected before blessing. Printed after -Mode baseline
# and on demand with -Mode census (reads baseline-v3, runs nothing).
function Write-Census {
    $declared = [ordered]@{}
    foreach ($f in @((Join-Path $here 'chk3_oracle.lua'), (Join-Path $here 'chk3_oracle_ui.lua'))) {
        if (-not (Test-Path -LiteralPath $f)) { continue }
        foreach ($m in [regex]::Matches((Get-Content -LiteralPath $f -Raw), "(?:(?:put|out|rec|recp|recn)\((?:fmt\()?|= fmt\()'([A-Za-z_][A-Za-z0-9_]*)[ ']")) { $declared[$m.Groups[1].Value] = $true }
    }
    $lines = @{}; $distinct = @{}
    # 6 Sep 2026 (Main 1c): one census over the union of the files. Adding per-file distinct
    # counts reported a constant present in two files as distinct=2 and never flagged it.
    $paths = @(foreach ($s in @('h1-chk_results', 'h1-chk_results_ui', 'gui-chk_results', 'gui-chk_results_ui')) {
        $p = Join-Path $expectedDir "$s.txt"; if (Test-Path -LiteralPath $p) { $p } })
    foreach ($row in ([ChkDigest]::KindCensus([string[]]$paths) -split "`n")) {
        $c = $row -split "`t"; if ($c.Count -ne 3) { continue }
        $lines[$c[0]] = [int]$c[1]
        $distinct[$c[0]] = [int]$c[2]
    }
    Write-Host 'CENSUS (h1 + gui baseline streams; record kinds declared by the two oracle files):'
    Write-Host '  note: distinct counts whole lines, ids included - a hint of liveness per kind, not proof that a value is live'
    $warn = 0
    foreach ($k in $declared.Keys) {
        $n = $(if ($lines.ContainsKey($k)) { $lines[$k] } else { 0 })
        $d = $(if ($distinct.ContainsKey($k)) { $distinct[$k] } else { 0 })
        $flag = if ($n -eq 0) { 'ZERO LINES' } elseif ($n -gt 1 -and $d -eq 1) { 'SINGLE VALUE (count may still carry information)' } else { '' }
        if ($flag) { $warn++ }
        Write-Host ('  {0,-24} lines={1,-8} distinct={2,-8} {3}' -f $k, $n, $d, $flag)
    }
    Write-Host ("CENSUS: {0} declared kinds, {1} flagged" -f $declared.Count, $warn)
}
if ($Mode -eq 'census') { Write-Census; exit 0 }

# ---------------------------------------------------------------- pinned inputs
$pins = @(
    @{ src = (Join-Path $here 'chk3_oracle.lua');    rel = 'games\BAR.sdd\luarules\gadgets\chk3_oracle.lua' },
    @{ src = (Join-Path $here 'chk3_oracle_ui.lua'); rel = 'games\BAR.sdd\luaui\Widgets\chk3_oracle_ui.lua' }
)
$luaUiConfigSrc = Join-Path $here 'chk3_luaui_config.lua'   # staged per-leg, never into the install
$startScript    = Join-Path $here 'chk3-startscript.txt'
$resultFiles    = @('chk_results.txt','chk_results_ui.txt')
# The 60% leg (30 Sep 2026; review row 86): the raw times of h8's sim frames ('pace <f> <frame start ms> <callin ms> <end
# ms>', hex float32, from frame 240 on; 3 Oct 2026, the operator's ruling 66: the WHOLE frame, from the engine's own frame
# start - the oracle's callin alone missed ~1.9 ms a frame, see chk3_oracle.lua) are kept beside the run ('h8-paceraw.tsv',
# never digested) and reduced here to 'h8-pace.txt'
# ('#B PACEPERLEG 0') by the operator's method (untrusted_old_notes\60-percent-idea.txt): over the window below, the
# allowance is frames per wall second x mean frame time = sum(dur) / T (measured, never read), and a frame is over the
# limit when its duration exceeds the time it had: 3 Oct 2026, the operator's ruling 69 - 1000 / (30 x the game speed the
# engine had set when it ran), the raw line's fifth field (the engine re-sets the speed every 2 s from the load and sends
# 30 x that speed frames a second, so one window-wide period - T / N, used until then - was not the time each frame
# had). First the settled speed must be
# below the requested 20 (else the candidate is not controller-limited: the operator's FAIL line, and the run stops for
# the operator); then the over-limit frames against $PaceTol. A window frame missing, a TIMEOUT line (the oracle's loud
# fail-safe) or no raw file digests as its own line and fails against the baseline. The window and the tolerance are set
# from the base engine's measurements (the wrapper prints them) and confirmed by the operator before the sweep.
# MEASURED 30 Sep 2026 (h8 alone, the quit at 3000): from the requested 20 the host's draw-reserve cap (GameServer.cpp:954-961)
# brings the speed down first and holds share ~0.85 (speed ~2.6) to ~1200; the 0.60 rule then takes over and from ~1560 the
# run sits at speed ~1.3 with share 0.50-0.56 (this interval is a subset of the profiler's 'Sim') - every 330-frame window
# from 1500 to 2429 read 'over 0' in runs-v3/20260930-172343-baseline and 20260930-172808-check (max frame 18-25 ms
# against a period of ~25 ms), while 1100-1429 straddled the transition (over 7 / 1, a 74-79 ms spike each). Under
# pace-allowance-1.0 the cap phase never ends (share ~0.86 throughout, over 11 in 1100-1429 already). Its over-limit frames
# cluster by slice (0-18 per 110 frames in runs-v3/20260930-174314-check, the capped speed lagging the frame time), so a
# 330-frame window could catch 0-3 of them by chance (11 in 1800-2129 there) while the base read 0-3 per 330 in four runs:
# over 990 frames the base read 1 / 0 / 1 / 0 and the fault 47 (windows evaluated offline on the raw files, pace_windows.py).
# 15 Oct 2026 (the operator): the load raised to 9,444 units (see the h8 leg); the window and the tolerance stay as below
# until they are re-measured on that load (the base engine read 4 and 3 frames definitely late in its first two runs there)
# 9 Nov 2026 (the operator): the load raised to 22,079 units (see the h8 leg), h8 after all the other legs again (see
# $PaceAlongside); the window and the tolerance stay as below (a faster test engine read 1, 1 and 1 frames definitely late, 1-4 possibly;
# the base engine 0 and 0)
$PaceWindow = @(1800, 2789)   # the trigger window (first, last frame): 990 frames inside the 0.60 equilibrium (see above)
$PaceTol = 5                  # over-limit frames the check allows - set 3 Oct 2026 from all the test results (the operator's rulings 69 and 70: it must fail the fault and pass the base engine, the control and the legit stand-in), each frame against the time it had, over four series - with no extra load and under the 4-core stress test, h8 after the other legs (tools/load-variance/logs/20261003-145026, -125719) and alongside them, the default (-173854, -161917): the base engine's 44 runs read at most 1 frame definitely late (2 possibly), the control 0-2 (2 possibly), the stand-in 0, the fault 30-67 definitely late (30: alongside, under the stress test); 5 keeps every passing run's possible count (at most 2) inside it and is under a fifth of the fault's lowest
function Write-PaceStream([string]$rawPath, [string]$outPath) {
    $lines = @()
    if (Test-Path -LiteralPath $rawPath) {
        $fr = @{}; $timeout = $false
        foreach ($l in [IO.File]::ReadLines($rawPath)) {
            # ruling 66 (3 Oct 2026): 'pace <f> <frame start> <callin> <end> <game speed>' - the frame's own start in whole
            # ms (the true start lies in [s, s + 1)), the oracle's GameFrame callin and GameFramePost in microseconds, one
            # scale; ruling 69: the game speed the engine had set (gs->speedFactor) read at the callin
            if ($l -match '^pace (\d+) ([0-9a-f]{8}) ([0-9a-f]{8}) ([0-9a-f]{8}) ([0-9a-f]{8})$') { $fr[[int]$Matches[1]] = @(((Convert-HexF32 $Matches[2]) + 0.5), (Convert-HexF32 $Matches[4]), (Convert-HexF32 $Matches[3]), (Convert-HexF32 $Matches[5])) }
            elseif ($l -match '^pace TIMEOUT') { $timeout = $true }
        }
        $lines += '#B PACEPERLEG 0'
        if ($timeout) { $lines += 'pace TIMEOUT waiting for the go marker' }
        $w0 = [int]$PaceWindow[0]; $w1 = [int]$PaceWindow[1]; $want = $w1 - $w0 + 1
        $have = @($w0..$w1 | Where-Object { $fr.ContainsKey($_) }).Count
        if ($have -ne $want) { $lines += ('pace window {0}-{1} frames {2} of {3} MISSING' -f $w0, $w1, $have, $want) }
        else {
            $starts = @($w0..$w1 | ForEach-Object { $fr[$_][0] }); $durs = @($w0..$w1 | ForEach-Object { $fr[$_][1] - $fr[$_][0] })
            $period = ($starts[-1] - $starts[0]) / ($want - 1)
            $speed = (1000.0 / $period) / 30.0
            $mean = ($durs | Measure-Object -Average).Average
            # ruling 69 (3 Oct 2026): the time each frame had, 1000 / (30 x the game speed set when it ran); a speed of 0 or
            # less (never set) gives a limit of 0, so every frame reads over it
            $sps = @($w0..$w1 | ForEach-Object { $fr[$_][3] })
            $lims = @($sps | ForEach-Object { if ($_ -gt 0) { 1000.0 / (30.0 * $_) } else { 0.0 } })
            $over = 0; $overDef = 0; $overPos = 0; $overWin = 0
            # ruling 68 (3 Oct 2026): the start is whole milliseconds (the true start in [s, s + 1); the midpoint above), so a
            # frame's length lies within 0.5 ms either side: definitely over its limit at its shortest, possibly at its longest
            for ($i = 0; $i -lt $want; $i++) {
                if ($durs[$i] -gt $lims[$i]) { $over++ }
                if (($durs[$i] - 0.5) -gt $lims[$i]) { $overDef++ }
                if (($durs[$i] + 0.5) -gt $lims[$i]) { $overPos++ }
                if ($durs[$i] -gt $period) { $overWin++ }
            }
            $spm = $sps | Measure-Object -Minimum -Maximum -Average
            Write-Host ('  [h8] 60% window {0}-{1}: period {2:0.00} ms (speed {3:0.00}), mean frame {4:0.00} ms, share {5:0.000}, game speed set {6:0.000}-{7:0.000} (mean {8:0.000}), frames over the time they had {9} (tolerance {10}; the millisecond start: definitely {11}, possibly {12}; over the window period, for comparison: {13})' -f $w0, $w1, $period, $speed, $mean, ($mean / $period), $spm.Minimum, $spm.Maximum, $spm.Average, $over, $PaceTol, $overDef, $overPos, $overWin)
            # (ruling 66, for comparison only: the part the leg timed until 3 Oct 2026, the oracle's callin to GameFramePost)
            $dursC = @($w0..$w1 | ForEach-Object { $fr[$_][1] - $fr[$_][2] }); $meanC = ($dursC | Measure-Object -Average).Average
            Write-Host ('  [h8]   the callin-to-end part alone: mean {0:0.00} ms, share {1:0.000}, max {2:0.00} ms; the whole frame max {3:0.00} ms ({4:0.00} x the mean)' -f $meanC, ($meanC / $period), ($dursC | Measure-Object -Maximum).Maximum, ($durs | Measure-Object -Maximum).Maximum, (($durs | Measure-Object -Maximum).Maximum / $mean))
            if ($speed -ge 19.6) { $lines += '60% check: speed ceiling reached, could not measure - not a fault; wait for the operator' }
            else { $lines += ('pace window {0}-{1} frames {2} speed below-ceiling over-limit {3}' -f $w0, $w1, $want, $(if ($overPos -le $PaceTol) { 'ok' } elseif ($overDef -gt $PaceTol) { 'FAIL ' + $overDef } else { 'UNDETERMINED ' + $overDef + '-' + $overPos + ' (the millisecond start rounding decides)' })) }
        }
        # the settling, for the window's choice (dev time): the mean period and frame over successive 110-frame slices
        $keys = @($fr.Keys | Sort-Object)
        if ($keys.Count -gt 0) {
            $lo = $keys[0]; $hi = $keys[-1]
            for ($a = $lo; $a + 109 -le $hi; $a += 110) {
                $b = $a + 109
                if (@($a..$b | Where-Object { -not $fr.ContainsKey($_) }).Count -gt 0) { continue }
                $ss = @($a..$b | ForEach-Object { $fr[$_][0] }); $dd = @($a..$b | ForEach-Object { $fr[$_][1] - $fr[$_][0] })
                $pp = ($ss[-1] - $ss[0]) / 109.0; $mm = ($dd | Measure-Object -Average).Average
                # ruling 69: over the time each frame had (1000 / (30 x its game speed)), as the window's verdict counts
                $ov = @($a..$b | Where-Object { $sp = $fr[$_][3]; ($fr[$_][1] - $fr[$_][0]) -gt $(if ($sp -gt 0) { 1000.0 / (30.0 * $sp) } else { 0.0 }) }).Count
                $sa = ($a..$b | ForEach-Object { $fr[$_][3] } | Measure-Object -Average).Average
                Write-Host ('  [h8] slice {0}-{1}: period {2:0.00} ms (speed {3:0.00}; game speed set, mean {7:0.000}) mean {4:0.00} ms share {5:0.000} over {6}' -f $a, $b, $pp, (1000.0 / $pp / 30.0), $mm, ($mm / $pp), $ov, $sa)
            }
        }
    }
    if ($lines.Count -eq 0) { $lines = @('#B PACEPERLEG 0', 'pace-UNAVAILABLE no raw timer file') }
    Set-Content -LiteralPath $outPath -Value ($lines -join "`n") -NoNewline
}
# Timing checks (30 Sep 2026; review rows 76, 80, 81; the operator's ruling of 30 Sep 2026): the raw draws of gui2 and
# gui3 (chk_draws.txt, one line per DrawWorld: 'draw <draw frame> <game frame> <offset> <paused> <selected> <speed>
# <wall ms>', the floats as the oracle's hex float32) are kept beside the run ('<tag>-drawsraw.tsv', never digested)
# and reduced here to '<tag>-draws.txt', one '#B DRAWSPERLEG <check>' block per check:
#   gui3 rtbehind   - no unpaused draw of 61-360 has an interpolation offset below zero (the base: none by
#                     construction, Game.cpp:1265-1335)
#   gui3 lightdraws - some sim frame at speed 0.1 (the dips before its holds; 61-360, unpaused) was drawn twice or more
#                     (the base draws whenever the loop comes round: ~1000 draws over ~32 such frames, 29 of them twice or
#                     more; a draw held to the sim rate never does - 0 of 29 under rt-draw-held-to-the-sim-rate). 1 Oct
#                     2026: the speed-0.1 frames, not the speed-1 ones - at speed 1 a healthy engine drawing below 30 fps
#                     would never draw a frame twice; at 0.1 it would have to draw below 3 fps.
#   gui2 heavymax   - the MEDIAN game-frame gap between consecutive draws of 57-92 (every unit selected) against that of
#                     20-55 (no selection): FAIL when B's median is $HeavyMaxGap or more and at least $HeavyMaxRatio times
#                     A's (A's floored at 1). 1 Oct 2026: a median, not the share of gaps over 5 against a tolerance - a
#                     stall (the variance tool lands one suspension inside B every run: one catch-up gap of 11-15 frames
#                     among B's 14-19 draws) moves no median, a uniformly slower machine moves A and B alike, and the
#                     fault's cadence collapse is every draw. MEASURED: the fault (rt-draw-waits-on-the-selection,
#                     runs-v3/20260930-163351-check) B median 12, A 0; healthy B median 0-1, A 0-0.5, quiet or under the tool.
#                     1 Oct 2026, evening: a gap counts only when it runs AT THE SIM RATE - its wall time per frame within a
#                     half and twice the sim frame (1000 / (30 x speed) ms; the raw line's last field is the draw's wall
#                     clock). The variance run runs-v3/20261001-195535-check failed a healthy engine on 'B draws 2': the
#                     selection of every unit at 56 stalls the leg ~3 s (56 -> 71 took 3.0-5.0 s in that run and its
#                     baseline alike), the catch-up after it runs 12-15 frames per main-loop iteration with one draw each,
#                     and with the tool's suspension inside the stall the catch-up reached 86 - two draws in 57-92, both
#                     gaps catch-up gaps, median 15. The fault's gaps are long and at the sim rate (the sim runs, the draw
#                     waits: 12 frames in ~400 ms); a stall's gap is long and slow (15 frames in 3-5 s); a catch-up gap is
#                     long and fast (12-15 frames in 78-103 ms); a slower machine's gaps are short and at the sim rate on
#                     A and B alike; no sim-rate gap at all is no evidence of a collapse ('ok'). MEASURED offline over the
#                     raw draws of 230 runs since 30 Sep: every healthy run 'ok', 195535
#                     included; the fault's two runs (20260930-163351, 20261001-132035) 'FAIL' - B 3 draws, the sim-rate
#                     gap 12 against A's 1.
$HeavyMaxGap = 6      # B's median gap (frames) at or above which the selected stretch has lost its draw cadence
$HeavyMaxRatio = 4    # ... and at least this many times A's median (floored at 1): the healthy cost of a full selection is ~2x
# review row 61 (30 Sep 2026): the 'plate' class of the c2plate capture - the stock AO plate's core ring round the armllt
# on the flat (0, 0, 0.5) ground the widget shows under it, seen straight from above. MEASURED 30 Sep 2026
# (runs-v3/20260930-223023-baseline): the ring reads value 0.21-0.27 beside a ground of 0.31-0.34 (the stock shader
# paints the plate's black at ~25-35 %, not the texture's 87 % alpha), the region's ground has a low tail to 0.255 in
# specks of 100-200 px (the map's detail shading), the ring's blobs are 931 / 357 / 281 px within 30 px of A
$PlateVMax = 0.28
$PlateBlob = 500   # the blob floor: the ring's own blob is twice it, the largest speck under half
# 5 Oct 2026: the red class's core (Measure-Capture, the 9r / n04 / n04kill view): a red-class blob counts only when it holds a
# class pixel within $RedCoreH degrees of team 1's hue; the desert ground on the class's 0.6 cut holds none (9.75 and over)
$RedCoreH = 6.0
# 6 Oct 2026: row 365's minimap icons (Measure-Capture, c2icons): a pixel belongs to a team's icons when its largest channel
# difference from the team's icon colour is at most this; every icon holds a pixel within 1, no other pixel lies nearer than 56
$IconTol = 28
function Convert-HexF32([string]$h) {
    $b = New-Object byte[] 4
    for ($i = 0; $i -lt 4; $i++) { $b[$i] = [Convert]::ToByte($h.Substring(2 * $i, 2), 16) }
    return [BitConverter]::ToSingle($b, 0)
}
function Write-DrawsStream([string]$rawPath, [string]$outPath, [string]$tag) {
    $rows = New-Object System.Collections.Generic.List[object]
    if (Test-Path -LiteralPath $rawPath) {
        foreach ($l in [IO.File]::ReadLines($rawPath)) {
            if ($l -match '^draw (\d+) (-?\d+) ([0-9a-f]{8}) ([01]) (\d+) ([0-9a-f]{8}) ([0-9a-f]{8})$') {
                $rows.Add([pscustomobject]@{ d = [long]$Matches[1]; f = [int]$Matches[2]; off = (Convert-HexF32 $Matches[3]); paused = [int]$Matches[4]; sel = [int]$Matches[5]; speed = (Convert-HexF32 $Matches[6]); ms = (Convert-HexF32 $Matches[7]) })
            }
        }
    }
    $lines = @()
    $rd = { param($n) if ($n -gt 0) { 'read' } else { 'none' } }
    if ($tag -eq 'gui3') {
        $live = @($rows | Where-Object { $_.paused -eq 0 -and $_.f -ge 61 -and $_.f -le 360 })
        $below = @($live | Where-Object { $_.off -lt 0 }).Count
        $lines += '#B DRAWSPERLEG rtbehind'
        $lines += ('rtbehind draws {0} below-zero {1}' -f (& $rd $live.Count), $(if ($below -gt 0) { 'FAIL ' + $below } else { 'none' }))
        $one = @($live | Where-Object { [math]::Abs($_.speed - 0.1) -lt 0.01 })   # 1 Oct 2026: the speed-0.1 dips (see above)
        $multi = @($one | Group-Object f | Where-Object { $_.Count -ge 2 }).Count
        $lines += '#B DRAWSPERLEG lightdraws'
        $lines += ('lightdraws dip-frames {0} two-or-more-draws {1}' -f (& $rd $one.Count), $(if ($multi -gt 0) { 'present' } else { 'none' }))
        Write-Host ('  [{0}] lightdraws measured: {1} draws over {2} speed-0.1 frames, {3} of them drawn twice or more' -f $tag, $one.Count, @($one | Group-Object f).Count, $multi)
    } elseif ($tag -eq 'gui2') {
        $a = @($rows | Where-Object { $_.paused -eq 0 -and $_.f -ge 20 -and $_.f -le 55 })
        $b = @($rows | Where-Object { $_.paused -eq 0 -and $_.f -ge 57 -and $_.f -le 92 })
        $bsel = ($b.Count -gt 0) -and (@($b | Where-Object { $_.sel -le 0 }).Count -eq 0)
        # the median of the gaps that run at the sim rate (the header above): a gap of df frames whose wall time per frame lies
        # within a half and twice the sim frame; a stall's gap (slow) and a catch-up gap (fast) are left out, as are the
        # several draws of one frame (df 0)
        $med = { param($L) $g = @(); for ($i = 1; $i -lt $L.Count; $i++) { $df = $L[$i].f - $L[$i - 1].f; if ($df -lt 1) { continue }; $ft = 1000.0 / (30.0 * [math]::Max(0.01, [double]$L[$i].speed)); $pf = ([double]$L[$i].ms - [double]$L[$i - 1].ms) / $df; if ($pf -ge 0.5 * $ft -and $pf -le 2.0 * $ft) { $g += $df } }; if ($g.Count -eq 0) { return $null }; $g = @($g | Sort-Object); if ($g.Count % 2 -eq 1) { [double]$g[[int](($g.Count - 1) / 2)] } else { ([double]$g[[int]($g.Count / 2) - 1] + [double]$g[[int]($g.Count / 2)]) / 2 } }
        $medA = & $med $a; $medB = & $med $b
        $collapsed = ($null -ne $medB) -and ($medB -ge $HeavyMaxGap -and $medB -ge $HeavyMaxRatio * [math]::Max(1.0, $(if ($null -eq $medA) { 1.0 } else { $medA })))
        $lines += '#B DRAWSPERLEG heavymax'
        $lines += ('heavymax A draws {0} B draws {1} B-selected {2} B-cadence {3}' -f (& $rd $a.Count), (& $rd $b.Count), $(if ($bsel) { 'yes' } else { 'no' }), $(if ($collapsed) { 'FAIL' } else { 'ok' }))
        Write-Host ('  [{0}] heavymax measured: A draws {1} (median gap {2}), B draws {3} (median gap {4}); collapse at B median >= {5} and >= {6} x A: {7}' -f $tag, $a.Count, $medA, $b.Count, $medB, $HeavyMaxGap, $HeavyMaxRatio, $(if ($collapsed) { 'FAIL' } else { 'ok' }))
    }
    if ($lines.Count -eq 0) { $lines = @('#B DRAWSPERLEG none', 'draws-UNAVAILABLE no raw draw file') }
    Set-Content -LiteralPath $outPath -Value ($lines -join "`n") -NoNewline
}
# C1 (30 Sep 2026, review row 99): the paused END read's raw file (chk_uhmend.txt: the unsynced and the synced sample
# grids and ground reads of the same paused, drained frame, one group per game) is kept beside the run as
# '<tag>-uhmendraw.tsv', never digested, and reduced here to '<tag>-uhmend.txt': one '#B UHMPERLEG <game>' block with
# the count of compared values and the indices of the unequal ones per kind (base: game 1 none; game 2 'uhm ... unequal
# 36,52' on every reloading leg - two grid points cratered outside the local team's LOS, see chk3_oracle.lua endRead). A TIMEOUT line (the oracle's
# loud fail-safe) or a missing side digests as its own line, so it fails against the baseline.
$uhmEndLegs = @('h1', 'h4', 'h32', 'gui', 'sv', 'hc')
function Write-UhmEndStream([string]$rawPath, [string]$outPath) {
    $lines = @()
    if (Test-Path -LiteralPath $rawPath) {
        $game = $null; $pairs = @{}
        $flush = {
            if ($null -eq $game) { return }
            $script:uhmLines += ('#B UHMPERLEG ' + $game)
            foreach ($k in @('uhm', 'uhmt', 'dgu')) {
                $a = $pairs["$k synced"]; $b = $pairs["$k unsynced"]
                if ($null -eq $a -or $null -eq $b) { $script:uhmLines += ('{0} MISSING synced={1} unsynced={2}' -f $k, ($null -ne $a), ($null -ne $b)); continue }
                $ta = @($a -split ' '); $tb = @($b -split ' ')
                if ($ta.Count -ne $tb.Count) { $script:uhmLines += ('{0} count-mismatch synced={1} unsynced={2}' -f $k, $ta.Count, $tb.Count); continue }
                $bad = @(); for ($i = 0; $i -lt $ta.Count; $i++) { if ($ta[$i] -ne $tb[$i]) { $bad += ($i + 1) } }
                $script:uhmLines += ('{0} values {1} unequal {2}' -f $k, $ta.Count, $(if ($bad.Count) { $bad -join ',' } else { 'none' }))
            }
            foreach ($t in $pairs.Keys) { if ($t -like 'TIMEOUT*') { $script:uhmLines += ('uhmend ' + $t) } }
        }
        $script:uhmLines = @()
        foreach ($l in [IO.File]::ReadLines($rawPath)) {
            if ($l -match '^endread game=(\d+) ') { & $flush; $game = $Matches[1]; $pairs = @{} }
            elseif ($l -match '^endread TIMEOUT state=(\S+) game=(\d+) ') { & $flush; $game = $Matches[2]; $pairs = @{ ('TIMEOUT state=' + $Matches[1]) = $true } }
            elseif ($l -match '^(uhm|uhmt|dgu) (synced|unsynced) (.*)$') { $pairs[$Matches[1] + ' ' + $Matches[2]] = $Matches[3] }
        }
        & $flush
        $lines = $script:uhmLines
    }
    if ($lines.Count -eq 0) { $lines = @('#B UHMPERLEG none', 'uhmend-UNAVAILABLE no END read was written') }
    Set-Content -LiteralPath $outPath -Value ($lines -join "`n") -NoNewline
}
# K17 (30 Sep 2026, the operator's ruling for review row 34): gui2's raw outside-callin frame reads; never digested itself -
# the collection below reduces each window to the set of offsets per kind and writes the digested '<tag>-k17.txt'
function Write-K17Stream([string]$rawPath, [string]$outPath) {
    $lines = @('#B K17PERLEG none', 'k17-UNAVAILABLE no raw read file')
    if (Test-Path -LiteralPath $rawPath) {
        $lines = @(); $sets = @{ Update = @{}; DrawWorld = @{}; DrawScreen = @{} }
        foreach ($l in [IO.File]::ReadLines($rawPath)) {
            if ($l -match '^k17 (\w+) (-?\d+) (-?\d+)$') { if ($sets.ContainsKey($Matches[1])) { $sets[$Matches[1]][[int]$Matches[2] - [int]$Matches[3]] = $true } }
            elseif ($l -match '^window (\d+)$') {
                $txt = @(foreach ($k in @('Update', 'DrawWorld', 'DrawScreen')) { $ks = @($sets[$k].Keys | Sort-Object); '{0}={1}' -f $k, $(if ($ks.Count) { $ks -join ',' } else { '-' }) })
                $lines += ('#B K17PERLEG ' + $Matches[1]); $lines += ('k17 offsets ' + ($txt -join ' '))
                $sets = @{ Update = @{}; DrawWorld = @{}; DrawScreen = @{} }
            }
        }
    }
    Set-Content -LiteralPath $outPath -Value ($lines -join "`n") -NoNewline
}
$blockMarkers   = @('#B ','frame: ')   # our own block header, and DumpState's per-frame header

foreach ($p in $pins) {
    if (-not (Test-Path $p.src)) { Write-Host "MISSING PINNED FILE: $($p.src)"; exit 4 }
    $p.dst  = Join-Path $Install $p.rel
    $p.hash = (Get-FileHash $p.src -Algorithm SHA256).Hash
}

# readme.md: "script hash mismatch on disk (before or after the run) = TAMPERED, not
# PASS/FAIL". That needs a STORED reference. Until this block existed there was none in
# the comparison path: $p.hash was recomputed from the source on every run and then
# checked only against the copy staged into the install, which proves the copy is
# faithful and says nothing about whether the pinned file is still the one the baseline
# was taken with. An edited oracle was staged, hashed, "verified" and run. pins.sha256
# was written at baseline time and never read by anything.
$pinRefFile = Join-Path $expectedDir 'pins.sha256'
if ($AllowPinMutation -and $null -ne $SealedExpected) {
    Write-Host 'REFUSED: -AllowPinMutation cannot be used with sealed values.'
    exit 4
}
if ($AllowPinMutation) {
    Write-Host '*** -AllowPinMutation: the pinned-file tamper check is DISABLED for this run.'
    Write-Host '*** This is a dev-tool mode. A run made this way is not a check of anything shippable.'
}
if ($Mode -ne 'baseline' -and -not $AllowPinMutation) {
    $pinRef = @{}
    if ($null -ne $SealedPins -and $SealedPins.Count -gt 0) {
        $pinRef = $SealedPins                      # embedded in the compiled wrapper
    } elseif (Test-Path $pinRefFile) {
        foreach ($l in (Get-Content $pinRefFile)) {
            # [char[]] is required: .NET Framework has no Split(char, StringSplitOptions)
            # overload, so a bare char binds Split(char[]) and RemoveEmptyEntries is
            # silently ignored - the two-space separator then yields an empty middle
            # field and every key parses as the empty string.
            $kv = $l.Split([char[]]@([char]32,[char]9), [StringSplitOptions]::RemoveEmptyEntries)
            if ($kv.Count -ge 2) { $pinRef[$kv[1].Trim()] = $kv[0].Trim() }
        }
    }
    if ($pinRef.Count -eq 0) {
        Write-Host 'TAMPERED: no pinned-file reference to compare against'; exit 2
    }
    foreach ($p in $pins) {
        $n = Split-Path $p.src -Leaf
        if (-not $pinRef.ContainsKey($n)) { Write-Host "TAMPERED: no reference hash for $n"; exit 2 }
        if ($pinRef[$n] -ne $p.hash) {
            Write-Host ("TAMPERED: $n does not match the frozen hash (have {0}, expected {1})" -f `
                        $p.hash.Substring(0,12), $pinRef[$n].Substring(0,12))
            exit 2
        }
    }
}

# ---------------------------------------------------------------- preflight (PLAN 8.8)
# Fault 2.9: scratch work once left a modified oracle inside BAR.sdd. Refuse to run
# rather than baseline against a polluted archive.
$stray = @(Get-ChildItem (Join-Path $Install 'games\BAR.sdd') -Recurse -Filter 'chk*_*.lua' -ErrorAction SilentlyContinue)
if ($stray.Count -gt 0) {
    Write-Host 'PREFLIGHT-DIRTY: checker files already present in BAR.sdd - refusing to run:'
    $stray | ForEach-Object { Write-Host "    $($_.FullName)" }
    exit 5
}
# 16 Sep 2026: an opengl32.dll beside the engine would replace the system GL library for every gui process (the
# removed tracer worked that way). Nothing of the checker puts one there any more; finding one means the install is
# not stock. Refuse, like the stray checker files above.
$strayDll = Join-Path $Install 'opengl32.dll'
if (Test-Path -LiteralPath $strayDll) {
    Write-Host "PREFLIGHT-DIRTY: an opengl32.dll is present beside the engine ($strayDll) - the install is not stock"
    exit 5
}
# WAS AN EXPLICIT NAME LIST, AND IT DID NOT INCLUDE spring-inject-headless - which is
# the ONLY binary the injection gate and the concurrency harness ever run. So the
# guard read as protection and could not fire for the thing under test. That is the
# P4-30 species, six lines below the comment recording P4-30. A wildcard cannot go
# stale when a new binary name appears; the Path filter is what scopes it to us.
# ANCHORED WITH A TRAILING SEPARATOR. Without it "...\installs\w1" is a prefix of
# "...\installs\w10", so bucket w1 saw w10 and w11 as busy and exited 3 on EVERY case -
# in about ten seconds each, which meant it drained the shared queue and took ~40 of the
# 52 cases down with it. The identical trap is commented in the harness's
# Repair-ArchiveCache; the lesson was applied there and not here.
$instPrefix = $Install.TrimEnd([IO.Path]::DirectorySeparatorChar,
                               [IO.Path]::AltDirectorySeparatorChar) + [IO.Path]::DirectorySeparatorChar
$busy = Get-Process 'spring*' -ErrorAction SilentlyContinue |
        Where-Object { $_.Path -and $_.Path.StartsWith($instPrefix, [StringComparison]::OrdinalIgnoreCase) }
if ($busy) { Write-Host 'PREFLIGHT-BUSY: an engine process from this install is running - aborting'; exit 3 }

if ($Mode -eq 'baseline') { $GuiExe = 'spring-base.exe'; $HeadlessExe = 'spring-base-headless.exe' }

# ---------------------------------------------------------------- leg matrix (PLAN 5)
# CANDIDATE-SIDE ARMS.
# These three keys do NOT exist in the base engine - a full-tree search returns zero hits,
# ConfigVariable::GetMetaData() returns nullptr for them and every caller handles nullptr -
# so on base they are inert and the baseline is unaffected.  On a CANDIDATE that has them,
# they arm the exact paths three findings name as unreachable without the arm:
#
#   O043    "requires SimDrawFreeRun=0 / SimDrawContinuous=0, keys absent from base"
#   A3F051  "clear schedule is keyed on the SimDrawOverlap key, absent from base"
#   UT-A    "dead-subject resolver unwired at SimDrawOverlap=0"
#
# Classifying these CAND-ARM - "never coverage" - conflated two different things: we cannot
# READ the key from base, but nothing stops us SETTING it, and setting it is precisely what
# the finding asks for. An arm we can write costs nothing and turns an unreachable path into
# a compared one.
#
# Values are the ones the findings state; none is guessed. That rule stands - but it was
# applied WRONGLY to two of these, and the correction is worth recording:
#
#   CobPredecode was held back as 'no value stated'. fault-triggers.md:220 says verbatim
#   'run CobPredecode=0 and =1 arms'. The values were stated all along; nobody read the
#   line. Armed 0/1/0 across h1/h4/h32 so the arms differ between legs.
#
#   LuaAllocLimitMB was held back as 'a per-machine springsettings key'. It is not a
#   springsettings key at all - no such CONFIG exists in base; the ceiling comes from game
#   content, system.GetInt('LuaAllocLimit') in ModInfo.cpp:208, pinned to 1536 by BAR's
#   modrules.lua. The finding's whole point is that a candidate REPLACES that with an MB
#   ceiling, so the semantics fix the value rather than us guessing one.
#
# Both are unknown keys on base and therefore inert, which the passing baseline evidences.
# The three that name no key at all remain unarmed - there is nothing to write.
# ThreadPinPolicy = 0 turns CPU core pinning OFF. It is not a tuning preference - without
# it the harness blocks itself. The engine default is SystemDefault, which on Windows is
# THREAD_PIN_POLICY_PER_PERF_CORE (Win/CpuTopology.cpp:230-231), and under that policy
# ThreadPool.cpp:641-645 pins the MAIN thread to a single logical CPU chosen as the top bit
# of the allowed mask - deterministically the SAME core for every instance. Measured: h1,
# h4 and gui all set 'Main thread CPU affinity mask set: 0x40000000', so the concurrent
# legs shared one core, and any other Spring process on the machine landed there too. With
# a co-tenant engine present a leg starved through loading and the engine's own watchdog
# fired ('[Watchdog] Hang detection triggered', main thread) before frame 0 - reproduced
# three times.
# With the policy at 0, ThreadPool.cpp:643 takes the ': 0' branch, mainAffinity is left
# unrestricted and workers get workerAvailCores whole, so Windows schedules them. Spring
# still chooses the thread COUNT, which is what WorkerThreadCount varies per leg.
$cfgCommon = @('VSyncGame = 0','HangTimeout = 600','ThreadPinPolicy = 0',
               'SimDrawFreeRun = 0','SimDrawContinuous = 0','SimDrawOverlap = 0','LuaAllocLimitMB = 32',
               # C2 (2 Sep 2026): another compared configuration. Factory newborns
               # inherit the factory's group and, when that group is selected, the
               # selection (Unit.cpp SetGroup fromFactory gates) - default-off
               # engine configs, turned on for ALL legs so the churn's grouped
               # factories exercise the auto-add path and the grp/sel records
               # carry it. Leg-invariant: same value on every leg.
               'AutoAddBuiltUnitsToFactoryGroup = 1','AutoAddBuiltUnitsToSelectedGroup = 1')
# The gui leg exists for the DRAW LOOP (M2, FW-W11, ProfilerMapRace, A3F053), not
# for visual fidelity, and its sim phase was the run's long pole - 39.5s against
# h1's 16.1s on the same 1800 frames, because rendering competes with the sim.
#
# Only the RESOLUTION is reduced. An earlier attempt also set AdvUnitShading=0,
# AdvMapShading=0, Water=0 and friends; that made a BAR gfx gadget fail at load and
# took the ENTIRE unsynced LuaRules VM down with it
# ("LuaRules/draw.lua:9 ... LUA_ERRRUN callin=LoadCode"), so the oracle's unsynced
# half - which does all the file writing - never existed and the leg produced no
# output at all. The wrapper reported FAIL-NORESULTS, correctly.
#
# That is a live instance of the GadgetErrorStarvation / UT-A2 class the coverage
# map lists, and a reminder that the render settings are part of the content
# contract, not free tuning knobs.
$cfgGui    = $cfgCommon + @('Fullscreen = 0','WindowBorderless = 1',
                            'XResolutionWindowed = 800','YResolutionWindowed = 600',
                            'FullscreenEdgeMove = 0',
                            # R1-073 (6 Sep 2026): the gui leg is WINDOWED (Fullscreen = 0), so the
                            # key above never applied and the mouse at the window edge scrolled the
                            # camera every draw frame - a wall-clock input. MEASURED: the 'cam' line
                            # (GUIPERLEG) drifted across checkpoints on the gui leg (z 6143 -> 10817
                            # over one run, baseline 14 distinct lines vs control 4) while the
                            # headless legs' lines were identical run to run; CameraHandler.cpp:60/247.
                            'WindowedEdgeMove = 0')
# PathingThreadCount is set per leg, and it is a CAUTIONARY entry, not a working knob.
# It IS declared in base - QTPFS/PathManager.cpp:63 - which is why it was originally set here
# and why O018 was moved off CAND-ARM. That was wrong. The knob appears exactly TWICE in the
# whole engine: that CONFIG() line, and one read inside a static GetNumThreads() at :129 that
# NOTHING EVER CALLS. It is settable and consumed by nobody, so varying it changes nothing.
# "Declared" is not "consumed"; grep for call sites, not definitions.
#
# What actually exercises O018 ("which paths finish in a frame depends on machine load") is
# WorkerThreadCount above: it drives ThreadPool::GetNumThreads(), which is the value QTPFS
# PathManager really uses (413/467/484/536/576), and it is measurably live - the legs log 1,
# 4, 32 and 16 threads, and the QTPFS pfs-checksum is identical across all four.
#
# The key stays set because it costs nothing and it is a real CANDIDATE-side arm: a candidate
# that wires the knob up would make the legs disagree here.
#
# If the BASE legs disagree under this variation, that is a finding about the base engine and
# must be reported, not tuned away by reverting to a single value.
# PORTS COME FROM -PortBase SO TWO RUNS CAN COEXIST. They were hardcoded 8461-8464,
# which is one of the two things P4-23 measured as blocking concurrent runs: the four legs
# take a fixed block, so a second run collides on every one of them. A worker passes
# -PortBase 8471, 8481, ... and gets its own block of four.
# 26 Sep 2026: the block is base+0..+10 (eleven legs: the real-time leg +9, the player leg +10, both of
# 25 Sep 2026); the sweep worker spaces its slots 20 apart (tools\sweep\sweep-worker.ps1).
# The default is the original 8461, so every existing caller is byte-identical.
# This does NOT by itself make concurrency safe - the shared install is the other blocker,
# and P2-13 is the precedent that contention artefacts can be mistaken for findings, so a
# concurrent verdict still has to be shown equal to a serial one before it is trusted.
$legs = @(
    @{ tag='h1';  exe=$HeadlessExe; port=($PortBase + 0); cfg=$cfgCommon + @('WorkerThreadCount = 1', 'PathingThreadCount = 1', 'CobPredecode = 0', 'ChkHeadlessLeg = 1') },
    @{ tag='h4';  exe=$HeadlessExe; port=($PortBase + 1); cfg=$cfgCommon + @('WorkerThreadCount = 4', 'PathingThreadCount = 4', 'CobPredecode = 1', 'ChkHeadlessLeg = 1') },
    @{ tag='h32'; exe=$HeadlessExe; port=($PortBase + 2); cfg=$cfgCommon + @('WorkerThreadCount = 32','PathingThreadCount = 2', 'CobPredecode = 0', 'ChkHeadlessLeg = 1') },
    # B16 / N06 (25 Sep 2026): InvertQueueKey = 1 on the gui leg only - the engine's queue-key state (CGuiHandler::
    # GetQueueKeystate, read at construction from this config) is then ON without a key: 'Shift held' for the whole gui
    # run. An emulated Shift never becomes the modifier (KeyInput::Update takes keyMods from SDL_GetModState, the
    # physical state; measured 25 Sep 2026, the held-Shift build passed). Box drags and the group hotkeys read the
    # physical modifier directly, so they are untouched; gui2 keeps the default (its captures must stay as they are).
    @{ tag='gui'; exe=$GuiExe;      port=($PortBase + 3); cfg=$cfgGui + @('InvertQueueKey = 1') },
    # R1-031 (7 Sep 2026): 'sv' loads the creg savegame the h1 leg writes at f=4260 (the UI oracle's
    # 'save chk' at that frame; every leg writes one, h1's is the one loaded) and runs the remaining
    # 300 frames on h1's configuration. Started when h1 exits (after='h1'); its records begin at S
    # 4560 and are compared per-leg against its own baseline files and against h1 over the blocks it
    # has. Not part of -Mode quick.
    @{ tag='sv';  exe=$HeadlessExe; port=($PortBase + 4); cfg=$cfgCommon + @('WorkerThreadCount = 1', 'PathingThreadCount = 1', 'CobPredecode = 0', 'ChkHeadlessLeg = 1'); after='h1'; saveName='chk.ssf' },
    # R1-009 / N2-015 / N2-029 / R1-070 (7 Sep 2026): the client pair. 'hc' hosts a second game of the
    # stock script with one extra LISTED spectator (ChkClient, chk3-startscript-hc.txt); 'c1' joins it
    # as that spectator as soon as hc's console shows its server thread running (the UDP listener is
    # created before that line: rts/Net/GameServer.cpp:171 vs :265), records the shared game and quits
    # itself at f=330 (cfg ChkQuitFrame -> chk3_oracle.lua unsynced GameFrame -> quitforce; the
    # engine sends NETMSG_QUIT from ~CNetProtocol, rts/Net/Protocol/NetProtocol.cpp:42, so the host
    # sees a real 'normal quit' connection loss, GameServer.cpp:1107); 'c2' is the SAME player
    # relaunched 5 s after c1 has exited (past the server's one-second disconnect window, see
    # Start-DueDependents): a listed player whose link is gone may rejoin while canReconnect
    # holds (BindConnection, GameServer.cpp:2977) and is sent the packet cache (:3040), so it
    # resimulates the game from frame 0 and records it to END. hc (ChkPairHost = 1) keeps running past END until
    # the wrapper writes 'chk3-quit.txt' into its write dir when c2 has exited ('releases', Release-FinishedHosts; the
    # oracle polls the marker every 0.5 s - chk3_oracle.lua PAIR_HOST), then pauses, takes its END read and quits; no
    # frame count ends it. Until 5 Oct 2026 it ran on to a fixed ChkQuitFrame of 26400, which a slow host reached
    # before c2 had left (the END read missing, runs 20261005-035224 / -040129); a host paused at END
    # instead starves a client that needs frames past END (N2-029-rejoin-gets-no-packet-cache: both ran into the
    # 10-minute box, the sweep of 5 Oct 2026). So its server outlives c2's catch-up by construction: a server that dies first takes its
    # unacknowledged packets with it and the client stalls until NetworkTimeout (120 s). Measured 7 Sep
    # 2026 with a fixed quit at 16800: c2 reached END 3.5 s AFTER hc had quit, on buffered packets only.
    # Nothing is recorded past END, so the host's wall-clock quit frame is not in any record. A client leg
    # sends nothing to its host (chk3_oracle.lua sendToHost) - it observes. The pair joins NO existing
    # leg: a host with two clients rebroadcasts the sync responses in arrival order, which would have
    # made h1/h4's '#B NETSEQ 33' net-timed; 'multi' selects the per-player projection instead.
    # 5 Oct 2026 (the operator's approved config line): the pair legs wait for each other's start up to 600 s, the wrapper's
    # own leg box (InitialNetworkTimeout, 30 s by default, GlobalConfig.cpp:15). The server drops a pre-game player whose
    # link has been silent that long (GameServer.cpp:2011, CheckTimeout(0, !gameHasStarted) -> UDPConnection.cpp:774-776),
    # and a client gives up on a silent server alike (PreGame.cpp:354, Game.cpp:1184). Under the sweep's simultaneous start
    # (sweep 6, 5 Oct 2026: B26-whole-map-height-change-not-pushed-to-presentation, gamepipeline45-midframe-live-read) hc
    # loaded for 72 s, its server dropped c1 ('Spectator ChkClient left the game:  timeout'), c1 stayed at frame -1 until
    # the 10-minute kill and c2 never started - a result decided by load. Now only a stall that outlasts the leg box ends it.
    @{ tag='hc'; exe=$HeadlessExe; port=($PortBase + 5); cfg=$cfgCommon + @('WorkerThreadCount = 1', 'PathingThreadCount = 1', 'CobPredecode = 0', 'ChkHeadlessLeg = 1', 'ChkPairHost = 1', 'InitialNetworkTimeout = 600'); script='host2'; multi=$true },
    @{ tag='c1'; exe=$HeadlessExe; port=($PortBase + 6); cfg=$cfgCommon + @('WorkerThreadCount = 1', 'PathingThreadCount = 1', 'CobPredecode = 0', 'ChkHeadlessLeg = 1', 'ChkClientLeg = 1', 'ChkQuitFrame = 330', 'InitialNetworkTimeout = 600'); script='client'; host='hc'; after='hc'; netFrameBound=230; startOn='[GameServer] Initialize: thread affinity'; multi=$true; client=$true },
    @{ tag='c2'; exe=$HeadlessExe; port=($PortBase + 7); cfg=$cfgCommon + @('WorkerThreadCount = 1', 'PathingThreadCount = 1', 'CobPredecode = 0', 'ChkHeadlessLeg = 1', 'ChkClientLeg = 1', 'InitialNetworkTimeout = 600'); script='client'; host='hc'; after='c1'; startDelaySeconds=$RejoinDelaySeconds; releases='hc'; multi=$true; client=$true }
    # Items 3/4/5 (16 Sep 2026): the gui2 leg, a normal leg of -Mode check and -Mode baseline (quick keeps its one
    # headless leg): the game with its DEFAULT widgets, its own 200-frame script (two NullAI teams, a spectator, unarmed
    # statics, a 3030-unit population), two paused holds captured from OUTSIDE the process (user32 PrintWindow +
    # Windows OCR, Measure-Capture) into '#B CAPPERLEG <name>' blocks. It starts with the other legs; measured: no
    # wall-time increase. Its window sits at x=960 beside gui's (WindowPosX; desktop 1920x1080) so the two never
    # overlap. Its own start script (made in Start-Leg): GameStartDelay = 4, a fixed GameID (BAR's ai_namer seeds the
    # AI names from it, so the player list's names are the same every run; GameServer.cpp:2167 wants 16 space-separated
    # bytes), PLAYER0 as a spectator with full view (every unit's icon is drawn and the unit count the minimap widget
    # rescales from is the whole population), modoptions chk_gui2 = 1 (the gui2-only phases of chk3_oracle.lua) and
    # teamcolors_anonymous_mode = disabled. The unsynced oracle holds the game paused three times (f=101, f=126, f=246), prints a
    # 'chkcap:' marker at each hold (the unheld 'pregame' capture was removed 18 Sep 2026), and quits at f=360
    # (ChkQuitFrame). The wrapper answers each
    # marker with an external capture of the window (Scan-Captures, PrintWindow) - nothing of the engine is used for
    # it. The GL tracer was removed the same day: it lived inside the game process and its own exit-time destructor
    # crashed the process, measured. -OnlyLeg gui2 runs it alone (~40 s).
    # 18 Sep 2026: gui2 quits before END, so like c1 it carries netFrameBound = ChkQuitFrame - 100 (the 100-frame margin
    # rule above, NetProjection: the demo's tail after the client's last frames is decided by the server thread's clock).
    # It stood at ChkQuitFrame = 260 with NO bound from 16 Sep 2026, so its frame-240 SYNCRESPONSE and frame-256 KEYFRAME
    # were in or out by the shutdown's wall time (baseline n=4, a later run n=5). The quit moved 260 -> 360
    # so the bound (260) keeps every message the record held before (frames 261-360 run no gui2 phase; the checkpoint
    # at f=300 is added).
    # B18 / N08 (25 Sep 2026): gui2 runs to 820 - the game over declared at 400, the end-game graph box shown at 440 and
    # held and captured at 720 ('endgraph'); its checkpoint records stop at 360 and the net record's bound stays 260
    @{ tag='gui2'; exe=$GuiExe; port=($PortBase + 8); cfg=$cfgGui + @('ChkGui2Leg = 1', 'ChkQuitFrame = 1050', 'WindowPosX = 960'); script='gui2'; capture=$true; luaUiConfig='default'; netFrameBound=260 }   # 1 Oct 2026: the 1020 hold's release quits the leg; 1050 is the backstop (5 Oct 2026: never while a hold is pending, chk3_oracle.lua holdPending)
    # The 60% leg 'h8' (30 Sep 2026; review row 86, untrusted_old_notes\60-percent-idea.txt; the operator's ruling of the same day:
    # (gui4 stood here 25-30 Sep 2026: the rendered real-time leg on this load at speed 1, after gui2 at x 960; its history in git)
    # headless, alone for its measured window - gui4, the rendered real-time leg on this load, went the same day, its kept rows
    # moved to gui2, the gui leg and the timing checks). The programme's 6.1K-unit bench game (chk3-startscript-h8.txt: 'Project
    # SD-129 v1.0' with the BAR-Bench.sdd mutator, the snapshot staged into the write dir, the programme's link keys) on a
    # headless engine with eight workers. It starts with the others (the load overlaps), pauses at frame 1 and waits for
    # 'chk3-go.txt' (Release-PaceLeg: written when every other leg has exited), then runs the bench under the server's pacing;
    # the unsynced oracle writes one raw timer pair per sim frame from 240 to the quit at 3000 (chk_pace.txt -> 'h8-paceraw.tsv';
    # 1560 until the first measurements of 30 Sep 2026: the cap of GameServer.cpp:954-961 holds share ~0.85 to ~1200 and the
    # 0.60 rule's equilibrium is only approached past 1559, so the run must reach it for the window to lie inside it),
    # never digested; Write-PaceStream reduces it). No record of the checker's beyond its presence blocks; its own Lua messages
    # leave the net record (ownLuaMsgsOut), as gui4's did.
    # 15 Oct 2026 (the operator): the bench load raised to 9,444 units - 3,365 copies of the snapshot's own units on their own
    # teams, 48 elmos from the unit each copies (tools\h8-load\make_h8_snapshot.py writes runtime-install\rt from
    # tools\h8-load\benchmark_snapshot.original.lua) - so a faster engine of the day runs the window at ~20 ms
    # a frame again (20.26 and 20.04 ms, speed ~1.0); a fixed amount, raised again when the engines get faster.
    # 9 Nov 2026 (the operator): raised again to 22,079 units - 16,000 copies in rounds (every unit but the 4 commanders
    # copied twice, then 3,850 of them spread evenly through the list a third time, each round at its own 48-elmo offset) -
    # so a faster test engine runs the window at ~22 ms a frame (21.81-22.58 ms,
    # speed 0.89-0.91, h8 after the other legs); team 0's limit raised to 18,000 at f=1 from teams 1-3's
    # (chk_pace_team0_limit in chk3-startscript-h8.txt, chk3_oracle.lua paceTeam0Limit; its most units at once 17,503).
    # Each count plays its own battle: at +15,800 team 0's AI was removed at f=2504 (another third-round pick), at +16,000
    # never - when the count changes, check h8's console for 'being removed from team'.
    @{ tag='h8'; exe=$HeadlessExe; port=($PortBase + 9); cfg=$cfgCommon + @('WorkerThreadCount = 8', 'PathingThreadCount = 8', 'CobPredecode = 1', 'ChkHeadlessLeg = 1', 'ChkPaceLeg = 1', 'ChkQuitFrame = 3000', 'LinkIncomingMaxPacketRate = 2048', 'LinkIncomingMaxWaitingPackets = 0', 'LinkIncomingPeakBandwidth = 1048576', 'LinkIncomingSustainedBandwidth = 1048576', 'LinkOutgoingBandwidth = 196608'); script='h8'; netFrameBound=2900; snapshot=$true; ownLuaMsgsOut=$true; goAfterAll=$true }
    # gui3 (25 Sep 2026, named 'pl' until 26 Sep 2026): the player leg - the stock game on the normal map with the stock widgets (luaUiConfig default,
    # as gui2) and a REAL PLAYER on a live team (chk3-startscript-pl.txt: team 0 the player's with the game's own
    # commander, team 1 a NullAI), for the scenes that need a player's own units under the stock widgets or a player's
    # real line of sight (test sessions N02 and N07; B13, B17): the gui leg loads no stock widget, and gui2's player
    # spectates from the first checkpoint (its team 0 owns nothing and is dead by frame 120; Team.cpp:269-272 demotes a
    # dead team's players). Speed 1 from the start, captures at held frames (the gui2 hold machine), the synced half
    # runs only its own 'pl-' phases (the gui4 pattern); quit at 360 with the net record's bound 100 below it (5 Oct 2026: never while its last hold, plq0 at 310, is pending - chk3_oracle.lua holdPending; nothing recorded past 310 - the widget's REC_LAST). It starts
    # after gui's exit at the default window position (x 0): gui2 is the only other rendered leg then.
    @{ tag='gui3'; exe=$GuiExe; port=($PortBase + 10); cfg=$cfgGui + @('ChkPlLeg = 1', 'ChkQuitFrame = 360'); script='gui3'; capture=$true; luaUiConfig='default'; netFrameBound=260; after='gui' }
)
if ($Mode -eq 'quick') { $legs = @($legs[0]) }
if ($OnlyLeg) {
    $legs = @($legs | Where-Object { $_.tag -eq $OnlyLeg })
    # rt (25 Sep 2026): a single-leg diagnosis run starts the leg at once - its parent is not in the run
    foreach ($l in $legs) { if ($l.ContainsKey('after')) { $l.Remove('after') } }
}
$legsListed = @()
if ($LegList) {
    if ($OnlyLeg -or $Mode -ne 'check') { Write-Host 'REFUSED: -LegList runs with -Mode check only, and not with -OnlyLeg.'; exit 2 }
    $legsListed = @($LegList -split '[,\s]+' | Where-Object { $_ })
    $known = @($legs | ForEach-Object { $_.tag })
    $bad = @($legsListed | Where-Object { $known -notcontains $_ })
    if ($bad.Count) { Write-Host ('REFUSED: -LegList names no such leg: ' + ($bad -join ', ')); exit 2 }
    if (($legsListed -contains 'sv') -and -not ($legsListed -contains 'h1')) { Write-Host 'REFUSED: -LegList sv needs h1 (sv loads the save h1 writes).'; exit 2 }
    # gui2's '#B CAPPERLEG k18' block holds a line per sampled window, gui2's and gui3's (Start-K18Sampler; the K18 floor
    # counts both): gui2 without gui3 loses gui3's line (MEASURED 4 Oct 2026, runs-v3/20261004-005226-check)
    if (($legsListed -contains 'gui2') -and -not ($legsListed -contains 'gui3')) { Write-Host 'REFUSED: -LegList gui2 needs gui3 (its K18 block holds the sampled windows of gui2 and gui3).'; exit 2 }
    $grp = @(@('hc', 'c1', 'c2') | Where-Object { $legsListed -contains $_ })
    if ($grp.Count -and $grp.Count -ne 3) { Write-Host 'REFUSED: -LegList runs hc, c1 and c2 together (the clients join hc; c2 releases it).'; exit 2 }
    $legs = @($legs | Where-Object { $legsListed -contains $_.tag })
    foreach ($l in $legs) { if ($l.ContainsKey('after') -and -not ($legsListed -contains $l.after)) { $l.Remove('after') } }
    Write-Host ('*** -LegList: only ' + (($legs | ForEach-Object { $_.tag }) -join ', ') + ' run - a partial check, NEVER a full green pass ***')
}

function Stage-Pins {
    foreach ($p in $pins) {
        New-Item -ItemType Directory -Force -Path (Split-Path $p.dst -Parent) | Out-Null
        Copy-Item $p.src $p.dst -Force
        if ((Get-FileHash $p.dst -Algorithm SHA256).Hash -ne $p.hash) { return $false }
    }
    return $true
}
function Unstage-Pins {
    $ok = $true
    foreach ($p in $pins) {
        if (-not (Test-Path $p.dst)) { $ok = $false }
        elseif ((Get-FileHash $p.dst -Algorithm SHA256).Hash -ne $p.hash) { $ok = $false }
        Remove-Item $p.dst -Force -ErrorAction SilentlyContinue
    }
    return $ok
}

# R1-031 (7 Sep 2026, measured on the prod copy): a save whose size had stayed the same for four polls was
# copied for the sv leg while the engine still held it open - the copy was zero-filled at the final size
# (10768609 bytes, first bytes 00 00 where the source read 1f 8b) and the sv leg died at startup with
# PreGame::LoadSaveFile 'saved by engine version ""' (FAIL-EXIT 1004). A size that stops changing is not
# completeness. A save is complete when no writer holds it (an exclusive open succeeds) and it starts with
# the gzip magic CGZFileHandler writes.
function Test-SaveComplete([string]$path) {
    try {
        $fs = [System.IO.File]::Open($path, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::None)
        try { $b1 = $fs.ReadByte(); $b2 = $fs.ReadByte() } finally { $fs.Dispose() }
        return ($b1 -eq 0x1f -and $b2 -eq 0x8b)
    } catch { return $false }
}
# the in-memory form of the completeness test: magic, and the whole gzip stream inflates without error
function Test-SaveBytes([byte[]]$bytes) {
    if ($null -eq $bytes -or $bytes.Length -lt 20 -or $bytes[0] -ne 0x1f -or $bytes[1] -ne 0x8b) { return $false }
    try {
        $ms = New-Object System.IO.MemoryStream(,$bytes)
        $gz = New-Object System.IO.Compression.GZipStream($ms, [System.IO.Compression.CompressionMode]::Decompress)
        $buf = New-Object byte[] 1048576; $total = 0L
        while (($n = $gz.Read($buf, 0, $buf.Length)) -gt 0) { $total += $n }
        $gz.Dispose(); $ms.Dispose()
        return ($total -gt 0)
    } catch { return $false }
}
function Init-LegDir([hashtable]$leg) {
    $d = Join-Path $legRoot $leg.tag
    New-Item -ItemType Directory -Force -Path (Join-Path $d 'LuaUI\Config') | Out-Null
    # gui2 (16 Sep 2026): a leg may carry its own LuaUI config (the five widgets items 3/4 observe); every other
    # leg gets the pinned one.
    # gui2 says 'default': no config is staged, so BAR's widget handler loads its stock default widget set (the
    # operator: gui2 is its own run and may use the default widgets); the pinned UI oracle loads with them.
    if ($leg.luaUiConfig -ne 'default') {
        $cfgLua = if ($leg.luaUiConfig) { $leg.luaUiConfig } else { $luaUiConfigSrc }
        Copy-Item $cfgLua (Join-Path $d 'LuaUI\Config\BYAR.lua') -Force
    }
    # PLAN 6.1: pre-seed the archive cache. A cold isolated write dir re-scans and
    # checksums ~1.2GB of map archives - measured 13.7s -> 0.06s with this present.
    # Copy the WHOLE cache dir: ArchiveCache*.lua alone is not enough. Seeding only
    # that left Game::LoadMap at 39,291 ms on the gui leg (four legs decompressing
    # the 242MB map at once with nothing shared); analyzedResourceMaps must come too.
    $srcCache = Join-Path $Install 'cache'
    if (Test-Path $srcCache) { Copy-Item $srcCache $d -Recurse -Force }
    # rt (25 Sep 2026): the benchmark snapshot the playback gadget's unsynced half opens from the write dir
    # (io.open('benchmark_snapshot.lua')); staged under the install at rt\benchmark_snapshot.lua
    if ($leg.snapshot) { Copy-Item -LiteralPath (Join-Path $Install 'rt\benchmark_snapshot.lua') -Destination (Join-Path $d 'benchmark_snapshot.lua') -Force }
    $cfg = Join-Path $outDir "$($leg.tag).cfg"
    Set-Content $cfg ($leg.cfg + ("HostPortDefault = {0}" -f $leg.port))
    # R1-023 (7 Sep 2026): the script of the SECOND game, read by the oracle gadget through
    # VFS.RAW from the write dir when the first game ends (chk3_oracle.lua onEnd -> Spring.Reload):
    # the same script with the modoption chk_second = 1, which shortens that game to 760 frames (660 until 18 Sep 2026).
    $second = Get-Content -LiteralPath $startScript -Raw
    if ($second -notmatch '(?m)^\s*maxspeed = 20;') { throw 'R1-023: cannot place chk_second - maxspeed line not found in the start script' }
    $second = $second -replace '(?m)^(\s*)maxspeed = 20;', ('$1maxspeed = 20;' + "`n" + '$1chk_second = 1;            // R1-023: the in-process second game (760 frames)')
    # B29 (24 Sep 2026): the second game runs on ANOTHER map - Special Creek 1.0 (16384 x 12288; it has water - mapinfo.lua
    # minheight -293 - but game 2's units never cross a shoreline there: 0 UnitEnteredWater lines in every healthy second game
    # of 30 Sep 2026, though 560 'u' samples of game 2 read y below 0 - runs-v3/20260930-172343-baseline; corrected 30 Sep 2026) after Supreme
    # Isthmus v1.7 (12288 x 12288) - so the LOS map size changes between the two games of one process (a port whose
    # snapshot slots are sized to the first map keeps them into the second, per the review). Every position the first
    # 760 frames use lies on land there (SMF heightmap, 332-445). The map archive lives in runtime-install\maps.
    if ($second -notmatch '(?m)^\s*MapName = Supreme Isthmus v1\.7;') { throw 'B29: cannot place the second map - MapName line not found in the start script' }
    $second = $second -replace '(?m)^(\s*)MapName = Supreme Isthmus v1\.7;', '$1MapName = Special Creek 1.0;   // B29: the second game on another map'
    # The AI half of the C2 finding (26 Sep 2026): the checker's reading AI (ChkAI, tools\chkai: the engine's NullAI plus
    # getSelectedUnits / Unit_getGroup / getGroups at the fixed frames 300, 320, ..., 640, logged as a 'chkora:ai' console
    # line the UI oracle records) on the local player's team 0 of the SECOND game, from this script - created at load like
    # the two NullAI sections above it, so nothing about it is net-timed. A runtime attach ('aicontrol') lands on a
    # net-timed frame, and the base engine crashes when a team is killed while its AI lives (EOH::DestroySkirmishAI, the
    # fault chk3_oracle.lua's aikill comment guards against): team 0 dies at 990 in the first game (the gui and h1 legs
    # crashed there on 26 Sep with the AI attached at 603), in the second it lives to the end. BAR's spawn gadget does not
    # MoveCtrl-hold an AI team's start unit (game_initial_spawn.lua:596): team 0's commander stands unheld through the
    # second game's first 90 frames. The player is a SPECTATOR there (the gui2 pattern below), viewing team 0 with full view
    # and full select off from the widget's load (chk3_oracle_ui.lua, 'specfullview 0'): the same ally team, LOS and
    # selection rights the player had. A human player on the AI's own team never starts the game (GameServer.cpp
    # CheckForGameStart waits for the player's ready state, which BAR's spawn gadget never sends for a player on an AI
    # team, game_initial_spawn.lua:457 - the gui leg stood at the second game's load on 26 Sep, runs-v3/20260926-191356),
    # and the first game showed the engine crash at that team's death with such a pairing.
    if ($second -notmatch '(?m)^\s*\[AI1\] \{ ShortName = NullAI; Version = 0\.1;    Name = ChkAI2; Host = 0; Team = 2; \}') { throw 'ChkAI: the [AI1] line not found in the start script' }
    $second = $second -replace '(?m)^(\s*)(\[AI1\] \{ ShortName = NullAI; Version = 0\.1;    Name = ChkAI2; Host = 0; Team = 2; \})', ('$1$2' + "`n" + '$1[AI2] { ShortName = ChkAI;  Version = 0.1;    Name = ChkAI3; Host = 0; Team = 0; }   // the reading AI (tools\chkai), second game only')
    if ($second -notmatch '(?m)^\s*\[PLAYER0\] \{ Name = ChkRunner; Team = 0; Spectator = 0; \}') { throw 'ChkAI: the [PLAYER0] line not found in the start script' }
    $second = $second -replace '(?m)^(\s*)\[PLAYER0\] \{ Name = ChkRunner; Team = 0; Spectator = 0; \}', '$1[PLAYER0] { Name = ChkRunner; Team = 0; Spectator = 1; }   // the second game: a spectator viewing team 0, the reading AI''s team'
    # Review row 45 (30 Sep 2026, GetTeamStartPosition): team 1 starts 16 elmos further south in the second game (4800, 1216
    # instead of 4800, 1200; land on Special Creek), so the start position the 'dg' column reads differs between the two games
    # of one process - a copy kept from the first game shows there. (Until then the value was the same in both games.)
    if ($second -notmatch '(?m)^\s*\[TEAM1\] \{ AllyTeam = 1; TeamLeader = 0; Side = Cortex; StartPosX = 4800; StartPosZ = 1200; \}') { throw 'row 45: the [TEAM1] line not found in the start script' }
    $second = $second -replace '(?m)^(\s*\[TEAM1\] \{ AllyTeam = 1; TeamLeader = 0; Side = Cortex; StartPosX = 4800; )StartPosZ = 1200; \}', '$1StartPosZ = 1216; }   // row 45: the second game''s own start position'
    Set-Content -LiteralPath (Join-Path $d 'chk3-startscript-second.txt') -Value $second -NoNewline
    return @{ dir = $d; cfg = $cfg }
}

# Stream pumps, one per leg, closed after the leg exits and before its console is read.
$script:pumps = @{}

function Start-Leg([hashtable]$leg) {
    $i = Init-LegDir $leg
    $legScript = $startScript
    if ($leg.saveName) {
        # R1-031: copy the save the parent leg wrote, and give this leg a start script that names it.
        # ILoadSaveHandler::FindSaveFile (rts/System/LoadSave/LoadSaveHandler.cpp:48) resolves a bare
        # name to 'Saves/<name>' under the data dirs, i.e. this leg's write dir.
        $src = Join-Path $legRoot ("{0}\Saves\{1}" -f $leg.after, $leg.saveName)
        if (-not (Test-Path -LiteralPath $src)) { throw ("R1-031: parent leg '{0}' left no save '{1}'" -f $leg.after, $src) }
        New-Item -ItemType Directory -Force -Path (Join-Path $i.dir 'Saves') | Out-Null
        # 8 Sep 2026: the save is copied as BYTES read through the cache and verified in memory (gzip magic, and the
        # whole stream inflates), then written. Measured with the rejoin delayed to 10/20 s: the readiness rule had
        # admitted a complete source, yet Copy-Item within F: produced full-size ZERO-FILLED copies twenty times over
        # five seconds, while a poller's buffered reads and cross-volume copies of the same source were valid at
        # every 100 ms sample of that window (runs-v3/20260908-013623-check). A copy that is checked before it is
        # written cannot hand the sv leg a file the parent never wrote.
        $dstSave = Join-Path $i.dir ("Saves\" + $leg.saveName)
        for ($try = 1; ; $try++) {
            $bytes = [System.IO.File]::ReadAllBytes($src)
            if (Test-SaveBytes $bytes) { [System.IO.File]::WriteAllBytes($dstSave, $bytes); break }
            if ($try -ge 40) { throw ("R1-031: the save '{0}' read from the parent leg is not a complete gzip after {1} reads" -f $leg.saveName, $try) }
            Start-Sleep -Milliseconds 250
        }
        $legScript = Join-Path $outDir ("chk3-startscript-{0}.txt" -f $leg.tag)
        $txt = Get-Content -LiteralPath $startScript -Raw
        if ($txt -notmatch '(?m)^\s*IsHost = 1;') { throw 'R1-031: cannot place SaveFile - IsHost line not found in the start script' }
        $txt = $txt -replace '(?m)^(\s*)IsHost = 1;', ('$1IsHost = 1;' + "`n" + '$1SaveFile = ' + $leg.saveName + ';')
        Set-Content -LiteralPath $legScript -Value $txt -NoNewline
    }
    if ($leg.script -eq 'host2') {
        # R1-009 pair host (7 Sep 2026): the stock script with one extra LISTED spectator, so the server
        # waits for that client before frame 0 (CheckForGameStart, rts/Net/GameServer.cpp:2196: a listed
        # player still UNCONNECTED after 30 s is skipped, a connected one must be INGAME) and a rejoin
        # under that name is a listed player's reconnection, never an anonymous '~' spectator join.
        $legScript = Join-Path $outDir ("chk3-startscript-{0}.txt" -f $leg.tag)
        $txt = Get-Content -LiteralPath $startScript -Raw
        if ($txt -notmatch '(?m)^\s*NumPlayers = 1;') { throw 'client pair: NumPlayers = 1 not found in the start script' }
        if ($txt -notmatch '(?m)^\s*\[PLAYER0\] \{ Name = ChkRunner; Team = 0; Spectator = 0; \}') { throw 'client pair: the [PLAYER0] line not found in the start script' }
        $txt = $txt -replace '(?m)^(\s*)NumPlayers = 1;', '$1NumPlayers = 2;'
        $txt = $txt -replace '(?m)^(\s*)(\[PLAYER0\] \{ Name = ChkRunner; Team = 0; Spectator = 0; \})', ('$1$2' + "`n" + '$1[PLAYER1] { Name = ChkClient; Team = 0; Spectator = 1; }')
        Set-Content -LiteralPath $legScript -Value $txt -NoNewline
    }
    if ($leg.script -eq 'gui2') {
        # Items 3/4/5 (16 Sep 2026): the stock script with a 4 s pregame, a fixed GameID (32 hex digits,
        # GameServer.cpp:2157 sscanf), PLAYER0 spectating, and two modoptions (see the leg table).
        $legScript = Join-Path $outDir ("chk3-startscript-{0}.txt" -f $leg.tag)
        $txt = Get-Content -LiteralPath $startScript -Raw
        if ($txt -notmatch '(?m)^\s*GameStartDelay = 0;') { throw 'gui2: GameStartDelay = 0 not found in the start script' }
        if ($txt -notmatch '(?m)^\s*maxspeed = 20;') { throw 'gui2: maxspeed = 20 not found in the start script' }
        if ($txt -notmatch '(?m)^\s*\[PLAYER0\] \{ Name = ChkRunner; Team = 0; Spectator = 0; \}') { throw 'gui2: the [PLAYER0] line not found in the start script' }
        if ($txt -notmatch '(?m)^\s*GameID = [0-9a-fA-F]+;') { throw 'gui2: the GameID line not found in the start script' }
        # MEASURED 16 Sep 2026: the pinned script's 32-digit GameID never applies on this build - GameServer.cpp:2167
        # parses it with sixteen unwidthed %hhx conversions, the first of which swallows all 32 digits, so the
        # sscanf count is 1, not 16, and the clock-seeded id stays ('grp GameID' varies run to run in every baseline,
        # and BAR's ai_namer, seeded from it, gives different AI names every run). Sixteen space-separated bytes
        # satisfy the same parser exactly, so gui2's names (the player list record) are the same every run.
        $txt = $txt -replace '(?m)^(\s*)GameStartDelay = 0;', '$1GameStartDelay = 4;'
        $txt = $txt -replace '(?m)^(\s*)GameID = [0-9a-fA-F]+;', '$1GameID = 5c 83 26 41 7d 19 3a fd ea 20 26 09 16 00 00 01;'
        $txt = $txt -replace '(?m)^(\s*)maxspeed = 20;', ('$1maxspeed = 20;' + "`n" + '$1chk_gui2 = 1;' + "`n" + '$1teamcolors_anonymous_mode = disabled;')
        $txt = $txt -replace '(?m)^(\s*)\[PLAYER0\] \{ Name = ChkRunner; Team = 0; Spectator = 0; \}', '$1[PLAYER0] { Name = ChkRunner; Team = 0; Spectator = 1; }'
        Set-Content -LiteralPath $legScript -Value $txt -NoNewline
    }
    if ($leg.script -eq 'h8') {
        # the 60% leg (30 Sep 2026; gui4's script until then): its own start script, a project file copied beside the run's
        # other scripts for the evidence
        $legScript = Join-Path $outDir ("chk3-startscript-{0}.txt" -f $leg.tag)
        Copy-Item -LiteralPath (Join-Path $here 'chk3-startscript-h8.txt') -Destination $legScript -Force
    }
    if ($leg.script -eq 'gui3') {
        # pl (25 Sep 2026): the player leg's own start script (chk3-startscript-pl.txt), copied the same way
        $legScript = Join-Path $outDir ("chk3-startscript-{0}.txt" -f $leg.tag)
        Copy-Item -LiteralPath (Join-Path $here 'chk3-startscript-gui3.txt') -Destination $legScript -Force
    }
    if ($leg.script -eq 'client') {
        # R1-009 pair client (7 Sep 2026): the fields ClientSetup reads (rts/Game/ClientSetup.cpp:50-56);
        # the game setup itself arrives from the host (NETMSG_GAMEDATA at BindConnection). HostIP is the
        # NAME the host resolves for its own listener ('[CPreGame] using server IP localhost' -> the
        # socket binds ::1, UDPListener::TryBindSocket): measured 7 Sep 2026, a client dialling
        # 127.0.0.1 was never heard and timed out after InitialNetworkTimeout (30 s).
        $hostLeg = @($legs | Where-Object { $_.tag -eq $leg.host })
        if ($hostLeg.Count -ne 1) { throw ("client pair: host leg '{0}' not in the leg table" -f $leg.host) }
        $legScript = Join-Path $outDir ("chk3-startscript-{0}.txt" -f $leg.tag)
        $ctxt = @('[GAME]', '{', "`tIsHost = 0;", "`tHostIP = localhost;", ("`tHostPort = {0};" -f $hostLeg[0].port), "`tMyPlayerName = ChkClient;", '}') -join "`n"
        Set-Content -LiteralPath $legScript -Value $ctxt -NoNewline
    }
    # NOT Start-Process. PowerShell's Start-Process loses the exit code whenever stdout
    # or stderr is redirected: -PassThru hands back a Process whose ExitCode is $null
    # even for a child that returned 7. Measured here across every switch combination -
    # only the no-redirection cases and a direct .NET Process report it:
    #
    #   redirect + WindowStyle Normal   ExitCode=[]   null=True
    #   redirect, NO WindowStyle        ExitCode=[]   null=True
    #   redirect + NoNewWindow          ExitCode=[]   null=True
    #   NO redirect                     ExitCode=[7]  null=False
    #   direct .NET Process             ExitCode=[7]  null=False
    #
    # The wrapper needs BOTH halves - the console text (the pin-load probe and the gui
    # load-phase wait read it) and the exit code (PLAN 8.1 / fault 1: a non-zero exit is
    # a FAIL) - so the process is started directly and its streams pumped to the files.
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName               = (Join-Path $Install $leg.exe)
    $psi.WorkingDirectory       = $Install
    $psi.UseShellExecute        = $false
    $psi.CreateNoWindow         = $false
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError  = $true
    # 1 Oct 2026: a rendered leg's window is shown without activation - SDL's own hint, read from the environment
    # (SDL_windowswindow.c WIN_ShowWindow: SW_SHOWNA; SDL 2.28.1 in runtime-install) - so it never holds the keyboard focus;
    # the engine never raises it. The rest of the isolation is applied to the window once it exists (Isolate-GameWindow).
    if ($leg.tag -in @('gui', 'gui2', 'gui3')) { $psi.Environment['SDL_WINDOW_NO_ACTIVATION_WHEN_SHOWN'] = '1' }
    $psi.Arguments = (@('--isolation','--isolation-dir', ('"{0}"' -f $Install),
                        '--config', ('"{0}"' -f $i.cfg),
                        '--write-dir', ('"{0}"' -f $i.dir),
                        ('"{0}"' -f $legScript)) -join ' ')

    $p = New-Object System.Diagnostics.Process
    $p.StartInfo = $psi
    [void]$p.Start(); Set-GamePriority $p

    # Asynchronous pumping, never ReadToEnd(): a leg's console is ~160 KB against a 4 KB
    # pipe buffer, so reading only after WaitForExit deadlocks the child. FileShare
    # ReadWrite so the gui load-phase wait can Select-String the file while it is being
    # written; bufferSize 1 so that wait sees each line as it lands rather than a buffer
    # later, which would delay the headless legs and cost wall time.
    $mk = { param($path) New-Object System.IO.FileStream(
                $path, [IO.FileMode]::Create, [IO.FileAccess]::Write,
                [IO.FileShare]::ReadWrite, 1, $true) }
    $oFs = & $mk (Join-Path $outDir "$($leg.tag)-console.txt")
    $eFs = & $mk (Join-Path $outDir "$($leg.tag)-stderr.txt")
    $script:pumps[$leg.tag] = @{
        o  = $oFs; e = $eFs
        ot = $p.StandardOutput.BaseStream.CopyToAsync($oFs)
        et = $p.StandardError.BaseStream.CopyToAsync($eFs)
    }
    return $p
}

# Drain and close a leg's pumps. Must run before anything reads that leg's console,
# or the pin-load probe can miss a line still sitting in flight.
function Close-Pump([string]$tag) {
    $pm = $script:pumps[$tag]
    if (-not $pm) { return }
    try { [void]$pm.ot.Wait(5000); [void]$pm.et.Wait(5000) } catch { }
    try { $pm.o.Dispose(); $pm.e.Dispose() } catch { }
    $script:pumps.Remove($tag)
}

# ---------------------------------------------------------------- run
$ran   = @{}
$procs = @{}
$script:isolated = @{}       # 1 Oct 2026: tag -> the rendered leg's window isolation evidence (Isolate-GameWindow)
$script:crashBoxes = @{}     # '<tag>|<hwnd>' -> closed / stuck / foreign (1 Oct 2026, $CloseCrashBox)
$script:crashBoxSw = [Diagnostics.Stopwatch]::StartNew()
if ($CloseCrashBox -and -not ('ChkCrashBox' -as [type])) {
    Add-Type -TypeDefinition @'
// 1 Oct 2026: the engine's modal crash box (a '#32770' dialog window owned by a leg's process) found, read and closed.
// Find(pid) returns one "hwnd|caption|text" line per visible dialog window of that process (the text: its Static
// children, read with WM_GETTEXT under a timeout, since GetWindowText cannot read a control of another process).
// Close(hwnd) posts WM_CLOSE to the dialog - the MessageBox returns and the engine continues into its own crash exit
// (Platform/errorhandler.cpp ExitSpringProcess). Nothing is killed here.
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;
public static class ChkCrashBox {
    delegate bool EnumProc(IntPtr h, IntPtr l);
    [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc cb, IntPtr l);
    [DllImport("user32.dll")] static extern bool EnumChildWindows(IntPtr p, EnumProc cb, IntPtr l);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] static extern bool IsWindow(IntPtr h);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr SendMessageTimeout(IntPtr h, uint msg, IntPtr w, StringBuilder l, uint flags, uint timeout, out IntPtr result);
    [DllImport("user32.dll")] static extern IntPtr SendMessageTimeout(IntPtr h, uint msg, IntPtr w, IntPtr l, uint flags, uint timeout, out IntPtr result);
    [DllImport("user32.dll")] static extern bool PostMessage(IntPtr h, uint msg, IntPtr w, IntPtr l);
    const uint WM_CLOSE = 0x0010, WM_GETTEXT = 0x000D, WM_GETTEXTLENGTH = 0x000E;
    const uint SMTO_ABORTIFHUNG = 0x0002;
    static string ClassOf(IntPtr h) { var sb = new StringBuilder(64); GetClassName(h, sb, sb.Capacity); return sb.ToString(); }
    static string CaptionOf(IntPtr h) { var sb = new StringBuilder(512); GetWindowText(h, sb, sb.Capacity); return sb.ToString(); }
    static string ControlText(IntPtr h) {
        IntPtr r;
        if (SendMessageTimeout(h, WM_GETTEXTLENGTH, IntPtr.Zero, IntPtr.Zero, SMTO_ABORTIFHUNG, 300, out r) == IntPtr.Zero) return "";
        int n = (int)r; if (n <= 0 || n > 8192) return "";
        var sb = new StringBuilder(n + 1);
        if (SendMessageTimeout(h, WM_GETTEXT, (IntPtr)(n + 1), sb, SMTO_ABORTIFHUNG, 300, out r) == IntPtr.Zero) return "";
        return sb.ToString();
    }
    public static string[] Find(int pid) {
        var found = new List<string>();
        EnumWindows((h, l) => {
            uint p; GetWindowThreadProcessId(h, out p);
            if (p != (uint)pid || !IsWindowVisible(h) || ClassOf(h) != "#32770") return true;
            var text = new StringBuilder();
            EnumChildWindows(h, (c, l2) => {
                if (ClassOf(c) == "Static") { var t = ControlText(c); if (t.Length > 0) { if (text.Length > 0) text.Append(" / "); text.Append(t.Replace("\r", " ").Replace("\n", " ")); } }
                return true;
            }, IntPtr.Zero);
            found.Add(h.ToInt64().ToString() + "|" + CaptionOf(h).Replace("|", "/") + "|" + text.ToString());
            return true;
        }, IntPtr.Zero);
        return found.ToArray();
    }
    // WM_CLOSE, measured 1 Oct 2026 on a synthetic MessageBox: the dialog ends (the caller's MessageBox returns) and the
    // process runs on; a posted WM_COMMAND IDOK (with or without the button's handle), a sent one, and BM_CLICK did not.
    public static bool Close(long hwnd) {
        var h = new IntPtr(hwnd);
        if (!IsWindow(h)) return false;
        return PostMessage(h, WM_CLOSE, IntPtr.Zero, IntPtr.Zero);
    }
    public static bool Alive(long hwnd) { return IsWindow(new IntPtr(hwnd)); }
}
'@
}
$sw    = [Diagnostics.Stopwatch]::StartNew()
try {
    if (-not (Stage-Pins)) { Write-Host 'TAMPERED: staging hash mismatch (pre-run)'; exit 2 }
    Write-Host ("pinned: " + (($pins | ForEach-Object { $_.hash.Substring(0,12) }) -join ' '))

    # SCHEDULING. Measured, not guessed - TWICE, because the first measurement stopped
    # being true:
    #
    # 2026-08, C: install: gui ALONE 58.2s total (map load 31s, radar icons 7.5s);
    # gui under 4-way contention: map load 62s, radar icons 62s, total ~165s. Starting
    # everything at once cost 150-184s. The gui leg loads the map's square textures and
    # ~1000 icon bitmaps, which headless skips entirely, and that phase starved - so gui
    # got an ADAPTIVE head start (wait for its own "Game::Load][8]" line), with h1
    # alongside because their bottlenecks are complementary (gui I/O-bound map textures,
    # h1 CPU-bound QTPFS init at one worker).
    #
    # RE-MEASURED 31 Aug on the <dev-tree> install and the starvation is GONE:
    #   all four legs at once   : gui load 14.5s, total 109.4s, full PASS
    #   adaptive head start     : gui load 13-14s, total 123.5s / 123.8s
    # gui's load under full contention now equals its uncontended load. The old numbers
    # almost certainly measured the pinning fault P1-16 records - for 468 runs every leg
    # shared ONE logical CPU, so "4-way contention" was four processes fighting over a
    # single core, not an I/O or core-count limit. With ThreadPinPolicy=0 enforced the
    # simultaneous launch is ~14s FASTER (h4/h32 no longer idle through gui's load), so
    # -HeadlessDelaySeconds defaults to 0; -1 restores the adaptive schedule and N gives
    # gui a fixed head start, kept as diagnosis affordances. If gui load times ever
    # regress toward the old numbers, suspect pinning before touching the schedule.
    # Items 3/4 + the 9q view (16 Sep 2026): EXTERNAL WINDOW CAPTURES. A capture leg's oracle prints a console
    # line 'chkcap:<name> <fields>' while the game is held paused and static; the wrapper answers it within one poll
    # (250 ms) by rendering that window into a bitmap through user32 PrintWindow (PW_RENDERFULLCONTENT: the window's
    # own content, independent of what covers it on the desktop) and saving '<tag>-cap-<name>.png' beside the
    # run's other raw files. Nothing of the engine is used and nothing is injected into it. The fields carry the
    # geometry of the regions in window pixels and the team colours, so the later measures come from the game's
    # own numbers, not from guesses.
    Add-Type -AssemblyName System.Drawing
    if (-not ('Chk.Cap' -as [type])) {
        Add-Type -Namespace Chk -Name Cap -MemberDefinition @'
[StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left, Top, Right, Bottom; }
[DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out RECT r);
[DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr hdc, uint flags);
[DllImport("user32.dll")] public static extern bool IsIconic(IntPtr h);
[StructLayout(LayoutKind.Sequential)] public struct POINT { public int X, Y; }
[DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
[DllImport("user32.dll")] public static extern IntPtr WindowFromPoint(POINT p);
[DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
[DllImport("user32.dll")] public static extern IntPtr GetWindowLongPtr(IntPtr h, int i);
[DllImport("user32.dll")] public static extern IntPtr SetWindowLongPtr(IntPtr h, int i, IntPtr v);
[DllImport("user32.dll")] public static extern bool SetLayeredWindowAttributes(IntPtr h, uint key, byte alpha, uint flags);
[DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr a, int x, int y, int cx, int cy, uint f);
[DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetClassName(IntPtr h, System.Text.StringBuilder s, int n);
[DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
'@
    }
    # B4 / K18 (25 Sep 2026): the display sampler - its own runspace, PrintWindow as fast as the call returns (~45-70 ms;
    # MEASURED 2009 samples over a solo gui2 run with a 16 ms sleep between calls, short of the floor) over every window
    # in a synchronized table leg -> handle that Scan-Captures fills as the sampled windows come up (gui2's); the widget's
    # two counter strips read at the block centres (x 246 + 12 i, rows 548 and 580 from the top), a sample kept when
    # the copies agree and the counter is not zero; a backward step when the counter is lower than that window's
    # previous kept sample. Stopped by a file; writes one line per window 'leg <tag> samples N backward M repeats R
    # torn T' for gui2's capture stream (the floor there is on the SUM: the operator's floor rule counts the check).
    # 30 Sep 2026 (review row 35): ONE runspace per window (the tag names it; the others are not read), so two windows
    # are sampled side by side instead of taking turns; the sample count is printed, not recorded (the floor is the
    # check's sizing, measured at dev time - the ok/FAIL 'floor' digest rule is gone).
    function Start-K18Sampler([hashtable]$wins, [string]$onlyTag, [string]$outFile, [string]$stopFile) {
        $ps = [PowerShell]::Create()
        [void]$ps.AddScript({
            param($wins, $onlyTag, $outFile, $stopFile)
            Add-Type -AssemblyName System.Drawing
            $st = @{}
            while (-not (Test-Path -LiteralPath $stopFile)) {
                $sampled = $false
                $tags = @(); try { $tags = @($wins.Keys) } catch { }
                if ($tags -contains '__hold') { Start-Sleep -Milliseconds 5; continue }   # a capture's own PrintWindow runs
                foreach ($tag in $tags) {
                    if ($tag -like '__*' -or $tag -ne $onlyTag) { continue }
                    $h = $wins[$tag]
                    if (-not $st.ContainsKey($tag)) { $st[$tag] = @{ samples = 0; backward = 0; repeats = 0; torn = 0; prev = [long]-1 } }
                    $s = $st[$tag]
                    try {
                        $rc = New-Object Chk.Cap+RECT
                        if ([Chk.Cap]::GetClientRect($h, [ref]$rc)) {
                            $w = $rc.Right - $rc.Left; $ht = $rc.Bottom - $rc.Top
                            if ($w -ge 624 -and $ht -ge 592) {
                                $bmp = New-Object System.Drawing.Bitmap $w, $ht
                                $g = [System.Drawing.Graphics]::FromImage($bmp); $hdc = $g.GetHdc()
                                $ok = [Chk.Cap]::PrintWindow($h, $hdc, 2); $g.ReleaseHdc($hdc); $g.Dispose()
                                if ($ok) {
                                    $sampled = $true
                                    $a = [long]0; $b = [long]0
                                    for ($i = 0; $i -lt 32; $i++) {
                                        if ($bmp.GetPixel(246 + 12 * $i, 548).R -ge 128) { $a = $a -bor ([long]1 -shl $i) }
                                        if ($bmp.GetPixel(246 + 12 * $i, 580).R -ge 128) { $b = $b -bor ([long]1 -shl $i) }
                                    }
                                    if ($a -ne $b) { $s.torn++ }
                                    elseif ($a -gt 0) {
                                        $s.samples++
                                        if ($s.prev -ge 0) { if ($a -lt $s.prev) { $s.backward++ } elseif ($a -eq $s.prev) { $s.repeats++ } }
                                        $s.prev = $a
                                    }
                                }
                                $bmp.Dispose()
                            }
                        }
                    } catch { }
                }
                # a short sleep only while no window is there to sample, so the loop does not spin
                if (-not $sampled) { Start-Sleep -Milliseconds 5 }
            }
            $lines = @()
            foreach ($tag in ($st.Keys | Sort-Object)) { $s = $st[$tag]; $lines += ("leg {0} samples {1} backward {2} repeats {3} torn {4}" -f $tag, $s.samples, $s.backward, $s.repeats, $s.torn) }
            Set-Content -LiteralPath $outFile -Value ($lines -join "`n") -NoNewline
        }).AddArgument($wins).AddArgument($onlyTag).AddArgument($outFile).AddArgument($stopFile)
        return @{ ps = $ps; handle = $ps.BeginInvoke(); out = $outFile; stop = $stopFile }
    }
    # 1 Oct 2026 (the operator): the physical mouse and keyboard are never touched or read - no cursor move, no cover, no
    # EnableWindow, no key reads (the 26-30 Sep forms: the 'cursor inside' note, Move-CursorOut, the input shield). The
    # engine follows the OS mouse (hover rings, the cursor sprite, the end-game box's hover; MouseInput.cpp
    # HandleSDLMouseEvent), so the game window is taken out of the OS's input routing instead: shown without activation
    # (the SDL hint in Start-Leg) and, once it exists, WS_EX_LAYERED | WS_EX_TRANSPARENT | WS_EX_NOACTIVATE at alpha 255 -
    # the mouse hit-test skips a layered transparent window (MEASURED on a stand-in window: WindowFromPoint over it answers
    # the window beneath with both bits set, and nothing without WS_EX_LAYERED), so no mouse message reaches it and a window
    # that cannot be activated never holds the focus the keyboard and the wheel go to. The engine's debug.emulate* input
    # enters its handlers directly and is untouched. Evidence: the style read back, the hit-test at the window's centre and
    # the foreground window polled once a second (Poll-Isolation), written per leg at its end; a rendered leg that exited
    # normally without the isolation is a run-condition failure (the check below the legs).
    function Isolate-GameWindow([IntPtr]$h, [string]$tag) {
        if ($h -eq [IntPtr]::Zero -or $script:isolated.ContainsKey($tag)) { return }
        $GWL_EXSTYLE = -20; $bits = [long](0x80000 -bor 0x20 -bor 0x8000000)   # WS_EX_LAYERED | WS_EX_TRANSPARENT | WS_EX_NOACTIVATE
        $iso = @{ tag = $tag; hwnd = [string]$h; applied = $false; styles = ''; hitTestGame = 0; polls = 0; foreground = 0; hitTestOther = '' }
        try {
            $ex = [long][Chk.Cap]::GetWindowLongPtr($h, $GWL_EXSTYLE)
            [void][Chk.Cap]::SetWindowLongPtr($h, $GWL_EXSTYLE, [IntPtr]($ex -bor $bits))
            [void][Chk.Cap]::SetLayeredWindowAttributes($h, 0, 255, 2)   # LWA_ALPHA, fully opaque: the window draws as before
            [void][Chk.Cap]::SetWindowPos($h, [IntPtr]::Zero, 0, 0, 0, 0, (0x1 -bor 0x2 -bor 0x4 -bor 0x10 -bor 0x20))   # NOSIZE|NOMOVE|NOZORDER|NOACTIVATE|FRAMECHANGED
            $ex2 = [long][Chk.Cap]::GetWindowLongPtr($h, $GWL_EXSTYLE)
            $iso.styles = ('0x{0:X}' -f $ex2)
            $iso.applied = (($ex2 -band $bits) -eq $bits)
        } catch { $iso.error = $_.Exception.Message }
        $script:isolated[$tag] = $iso
        Poll-Isolation -Force
        Write-Host ("  [{0}] input isolation: extended style {1} (layered, transparent, no-activate: {2}); the OS hit-test at the window's centre answers {3}" -f $tag, $iso.styles, $iso.applied, $iso.hitTestOther)
    }
    # once a second from the wait loops: the OS hit-test at each isolated window's centre and the foreground window
    $script:isoSw = [Diagnostics.Stopwatch]::StartNew()
    function Poll-Isolation([switch]$Force) {
        if (-not $Force -and $script:isoSw.ElapsedMilliseconds -lt 1000) { return }
        $script:isoSw.Restart()
        $fg = [Chk.Cap]::GetForegroundWindow()
        foreach ($tag in @($script:isolated.Keys)) {
            $iso = $script:isolated[$tag]; $h = [IntPtr][long]$iso.hwnd
            $pr = $procs[$tag]; $alive = $false; try { $alive = ($null -ne $pr -and -not $pr.HasExited) } catch {}
            if (-not $alive) { continue }
            $wr = New-Object Chk.Cap+RECT
            if (-not [Chk.Cap]::GetWindowRect($h, [ref]$wr)) { continue }
            $pt = New-Object Chk.Cap+POINT; $pt.X = [int](($wr.Left + $wr.Right) / 2); $pt.Y = [int](($wr.Top + $wr.Bottom) / 2)
            $under = [Chk.Cap]::WindowFromPoint($pt)
            $iso.polls++
            if ($under -eq $h) { $iso.hitTestGame++ }
            elseif ($iso.hitTestOther -eq '') { $sb = New-Object System.Text.StringBuilder 64; [void][Chk.Cap]::GetClassName($under, $sb, 64); $up = [uint32]0; [void][Chk.Cap]::GetWindowThreadProcessId($under, [ref]$up); $iso.hitTestOther = ('window {0} class {1} pid {2}' -f $under, $sb.ToString(), $up) }
            if ($fg -eq $h) { $iso.foreground++ }
        }
    }
    function Capture-Window([IntPtr]$h, [string]$path) {
        if ($h -eq [IntPtr]::Zero) { return $false }
        try {
            $rc = New-Object Chk.Cap+RECT
            if (-not [Chk.Cap]::GetClientRect($h, [ref]$rc)) { return $false }
            $w = $rc.Right - $rc.Left; $ht = $rc.Bottom - $rc.Top
            if ($w -le 0 -or $ht -le 0) { return $false }
            $bmp = New-Object System.Drawing.Bitmap $w, $ht
            $g = [System.Drawing.Graphics]::FromImage($bmp)
            $hdc = $g.GetHdc()
            # (26 Sep 2026: the display sampler holds while this call runs - no two PrintWindow calls on the window at once)
            if ($null -ne $script:k18win) { $script:k18win['__hold'] = 1 }
            try { $res = [Chk.Cap]::PrintWindow($h, $hdc, 2) }   # 2 = PW_RENDERFULLCONTENT
            finally { if ($null -ne $script:k18win) { [void]$script:k18win.Remove('__hold') } }
            $g.ReleaseHdc($hdc); $g.Dispose()
            $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
            return [bool]$res
        } catch { Write-Host ("  capture failed: " + $_.Exception.Message); return $false }
    }
    # THE MEASURES (items 3/4 + the 9q view). Regions come from the marker's fields (window pixels, top-left origin):
    #   minimap=x,y,w,h   'mm <team> <n>'  pixels of the team's colour class inside the minimap: HSV saturation >= 0.55
    #                     and value >= 0.35 (the map's own tones are duller), hue within 18 degrees of the team colour;
    #                     'mmicon <n>' all such pixels of any team. An icon drawn larger, smaller or not at all changes n.
    #   playerlist=x,y,w,h 'rows <n>' text rows (runs of scanlines holding >= 3 pixels of value >= 0.75) and one
    #                     'row <y0> <y1> <n>' per row; the roster names read by RapidOCR from the rectangle scaled x2
    #                     (tools\ocr\rapid_read.py, 6 Oct 2026, in place of Windows OCR; 'ocr-UNAVAILABLE ...' when the
    #                     reader cannot start or answer, loud, never empty).
    #   view (the 9q capture): 'red <n> <cx> <cy> <x0> <y0> <x1> <y1>' the team-1-red pixels (hue within 14 degrees
    #                     of the marker's team-1 colour, saturation >= 0.6, value >= 0.4) in the central 300x300 of
    #                     the window; 'redN ...' / 'redS ...' the same split at the median row: the reference unit
    #                     (north) and the test unit (south). A stale interpolation snapshot moves the south centroid.
    function Get-Hsv([int]$r, [int]$g, [int]$b) {
        $mx = [Math]::Max($r, [Math]::Max($g, $b)); $mn = [Math]::Min($r, [Math]::Min($g, $b)); $d = $mx - $mn
        $v = $mx / 255.0; $s = $(if ($mx -eq 0) { 0.0 } else { $d / [double]$mx })
        $h = 0.0
        if ($d -gt 0) {
            if ($mx -eq $r) { $h = 60.0 * ((($g - $b) / [double]$d) % 6) }
            elseif ($mx -eq $g) { $h = 60.0 * ((($b - $r) / [double]$d) + 2) }
            else { $h = 60.0 * ((($r - $g) / [double]$d) + 4) }
            if ($h -lt 0) { $h += 360.0 }
        }
        return @($h, $s, $v)
    }
    function Hue-Dist([double]$a, [double]$b) { $d = [Math]::Abs($a - $b); if ($d -gt 180) { $d = 360 - $d }; return $d }
    function Read-Pixels([string]$png) {
        # returns @{ w; h; px = byte[] BGRA }
        $bmp = New-Object System.Drawing.Bitmap $png
        $rect = New-Object System.Drawing.Rectangle 0, 0, $bmp.Width, $bmp.Height
        $data = $bmp.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::ReadOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $bytes = New-Object byte[] ($data.Stride * $bmp.Height)
        [System.Runtime.InteropServices.Marshal]::Copy($data.Scan0, $bytes, 0, $bytes.Length)
        $bmp.UnlockBits($data)
        $r = @{ w = $bmp.Width; h = $bmp.Height; stride = $data.Stride; px = $bytes }
        $bmp.Dispose()
        return $r
    }
    # (6 Oct 2026, the operator: RapidOCR for both OCR reads - the player-list names and gui3's grid-menu cell - in place of
    # Windows.Media.Ocr, whose answer on the same text the panel's background noise decided: 'name BamBamRVW missing' on control
    # check runs-v3/20261006-001336-check and on sweep 3's rt-drawing-copy-republished-on-a-net-message, the red line skipped.
    # MEASURED over every kept sweep capture, see tools\ocr\rapid_read.py. One reader process per run (tools\ocr\venv, made by
    # tools\ocr\setup.ps1), started by the first read and closed at the collection (Stop-OcrReader); a reader that cannot start
    # or answer gives 'ocr-UNAVAILABLE ...', loud.)
    $script:ocrProc = $null; $script:ocrError = $null
    function Start-OcrReader {
        if ($null -ne $script:ocrProc -and -not $script:ocrProc.HasExited) { return $script:ocrProc }
        if ($script:ocrError) { return $null }
        $py = Join-Path $here 'tools\ocr\venv\Scripts\python.exe'; $rd = Join-Path $here 'tools\ocr\rapid_read.py'
        if (-not (Test-Path -LiteralPath $py)) { $script:ocrError = "no OCR environment at $py (run tools\ocr\setup.ps1)"; return $null }
        try {
            $si = New-Object System.Diagnostics.ProcessStartInfo
            $si.FileName = $py; $si.Arguments = ('-X utf8 -u "{0}"' -f $rd)
            $si.UseShellExecute = $false; $si.CreateNoWindow = $true
            $si.RedirectStandardInput = $true; $si.RedirectStandardOutput = $true
            $si.StandardInputEncoding = New-Object System.Text.UTF8Encoding($false); $si.StandardOutputEncoding = New-Object System.Text.UTF8Encoding($false)
            $script:ocrProc = [System.Diagnostics.Process]::Start($si)
            return $script:ocrProc
        } catch { $script:ocrError = $_.Exception.Message; return $null }
    }
    function Stop-OcrReader {
        if ($null -eq $script:ocrProc) { return }
        try { $script:ocrProc.StandardInput.Close(); if (-not $script:ocrProc.WaitForExit(10000)) { $script:ocrProc.Kill() } } catch { }
        $script:ocrProc.Dispose(); $script:ocrProc = $null
    }
    function Ocr-Region([string]$png, [int]$x, [int]$y, [int]$w, [int]$h) {
        $p = Start-OcrReader
        if ($null -eq $p) { return @("ocr-UNAVAILABLE " + $(if ($script:ocrError) { $script:ocrError } else { 'no reader' })) }
        try {
            $p.StandardInput.WriteLine(("{0}`t{1},{2},{3},{4}" -f $png, $x, $y, $w, $h)); $p.StandardInput.Flush()
            $out = @()
            while ($true) {
                $ln = $p.StandardOutput.ReadLine()
                if ($null -eq $ln) { $script:ocrError = 'the OCR reader exited'; return @('ocr-UNAVAILABLE the OCR reader exited') }
                if ($ln -eq 'END') { break }
                $out += $ln
            }
            if ($out.Count -eq 0) { $out = @('ocr (no text)') }
            return $out
        } catch { return @("ocr-UNAVAILABLE " + $_.Exception.Message) }
    }
    function Measure-Capture([string]$png, [string]$name, [string]$fields) {
        $out = @()
        $f = @{}
        foreach ($kv in ($fields -split ' ')) { if ($kv -match '^([a-z]+)=(.*)$') { $f[$Matches[1]] = $Matches[2] } }
        $teams = @()
        if ($f.ContainsKey('teams')) {
            foreach ($tc in ($f['teams'] -split ';')) { if ($tc -match '^(\d+):(\d+),(\d+),(\d+)$') { $hsv = Get-Hsv ([int]$Matches[2]) ([int]$Matches[3]) ([int]$Matches[4]); $teams += @{ id = [int]$Matches[1]; h = $hsv[0]; s = $hsv[1]; r = [int]$Matches[2]; g = [int]$Matches[3]; b = [int]$Matches[4] } } }
        }
        $img = Read-Pixels $png
        $out += ("png {0}x{1}" -f $img.w, $img.h)
        $px = $img.px; $stride = $img.stride
        if ($f.ContainsKey('minimap') -and $f['minimap'] -match '^(\d+),(\d+),(\d+),(\d+)$') {
            $mx = [int]$Matches[1]; $my = [int]$Matches[2]; $mw = [int]$Matches[3]; $mh = [int]$Matches[4]
            # MEASURED 16 Sep 2026 over four captures of the same held frame (two gui2-only runs, a baseline and a
            # full check): the minimap render is not bit-identical run to run - 51 to 283 pixels differ by up to
            # 40 levels, all of them blended icon edges - so a count cut at saturation 0.8 moved by 70 and a cut at
            # 0.95 still moved by one. The pixels that are EXACTLY a team colour (the icon interiors, white texels
            # over the team colour with full alpha) were the same set, pixel for pixel, in all four. That set is
            # the record: per team its exact-colour pixel count and its 4-connected blobs (count, sorted larger
            # side, 3 pixels or more). An icon drawn at twice its size gains interior pixels; a missing icon loses
            # its blob. Icons too small to have an interior (2-3 pixels) are not seen by this measure.
            # (27 Sep 2026: the '9q' capture measures the dot team(s) only - dotteams=2, the sixteen static units of item 3 - so its
            # 'dots 2' at the 8000-unit hold, the engine-drawn path, is a record again; team 1's mm / mmblob lines there were the
            # chance that cost the capture its minimap field on 25 Sep: the removals at 190-229 under BAR's minimap widget's own clock)
            $dotTeams = $(if ($f.ContainsKey('dotteams')) { @($f['dotteams'] -split ',' | ForEach-Object { [int]$_ }) } else { @($teams | ForEach-Object { $_.id }) })
            # 1 Oct 2026: the 'grown' capture measures the dot team(s) only, as '9q' does - its landing (145-151 in nine runs today,
            # behind the population wave's stall) falls inside gui2's first churn window (121-170, a tick every six frames over
            # team 1's strip units and a 'group N' select), and the engine draws a SELECTED unit's minimap icon white
            # (UnitDrawer.cpp:580), so team 1's exact-colour count there was the churn's slice at the landing frame: 'mm 1 1' at
            # landings of 145-149, 2 and 8 at 151 (the variance runs' runs-v3/20261001-073446-check and -082624-check).
            $mmTeams = $(if ($name -eq '9q' -or $name -eq 'grown') { @($teams | Where-Object { $dotTeams -contains $_.id }) } else { $teams })
            $exact = @{}
            foreach ($tm in $mmTeams) { if ($tm.s -ge 0.2) { $exact[([int]$tm.r * 65536 + [int]$tm.g * 256 + [int]$tm.b)] = $tm.id } }
            $rows2 = @{}; $icon = 0
            foreach ($tm in $mmTeams) { if ($tm.s -ge 0.2) { $rows2[$tm.id] = @{ n = 0; core = New-Object 'System.Collections.Generic.HashSet[int]' } } }
            for ($yy = $my; $yy -lt [Math]::Min($my + $mh, $img.h); $yy++) {
                for ($xx = $mx; $xx -lt [Math]::Min($mx + $mw, $img.w); $xx++) {
                    $o = $yy * $stride + $xx * 4
                    $key = [int]$px[$o + 2] * 65536 + [int]$px[$o + 1] * 256 + [int]$px[$o]
                    if ($exact.ContainsKey($key)) { $tid = $exact[$key]; $rows2[$tid].n++; [void]$rows2[$tid].core.Add($yy * 4096 + $xx); $icon++ }
                }
            }
            foreach ($tid in ($rows2.Keys | Sort-Object)) {
                $out += ("mm {0} {1}" -f $tid, $rows2[$tid].n)
                $core = $rows2[$tid].core; $seen = New-Object 'System.Collections.Generic.HashSet[int]'; $sizes = @()
                foreach ($start in $core) {
                    if ($seen.Contains($start)) { continue }
                    $stack = New-Object 'System.Collections.Generic.Stack[int]'; $stack.Push($start); [void]$seen.Add($start)
                    $x0 = 99999; $y0 = 99999; $x1 = -1; $y1 = -1; $cnt = 0
                    while ($stack.Count -gt 0) {
                        $cur = $stack.Pop(); $cnt++
                        $cy = [int][Math]::Floor($cur / 4096); $cxx = $cur - $cy * 4096
                        if ($cxx -lt $x0) { $x0 = $cxx }; if ($cxx -gt $x1) { $x1 = $cxx }; if ($cy -lt $y0) { $y0 = $cy }; if ($cy -gt $y1) { $y1 = $cy }
                        foreach ($nb in @(($cur + 1), ($cur - 1), ($cur + 4096), ($cur - 4096))) { if ($core.Contains($nb) -and -not $seen.Contains($nb)) { [void]$seen.Add($nb); $stack.Push($nb) } }
                    }
                    if ($cnt -ge 3) { $sizes += [Math]::Max($x1 - $x0 + 1, $y1 - $y0 + 1) }
                }
                $out += ("mmblob {0} {1} {2}" -f $tid, $sizes.Count, (($sizes | Sort-Object) -join ','))
            }
            $out += ("mmicon {0}" -f $icon)
            # Item 3 'Minimap unit sizes' (operator, 17 Sep 2026): each dot's size. Per team the dots are the 4-connected
            # blobs of the team's EXACT-colour pixels (the set the mm and mmblob records above use) and the record is the
            # count and the sorted list of each dot's box (width x height). Until 18 Sep 2026 the blobs were taken over
            # the hue band of the dot's antialiased rim (hue within 16 degrees, saturation >= 0.6, value >= 0.35, three
            # pixels or more); MEASURED 17-18 Sep 2026 on the pristine engine at the 8000-unit hold: one rim pixel's
            # saturation shifted run to run and moved a 3x3 to 4x3 in 5 of 51 runs, while the exact interiors held in
            # every run (mm, mmblob). Interiors are small, one to a few pixels at 8000 units, so every blob counts. A dot
            # that keeps its old, larger size after a population gains interior pixels and its box stands out (both mm3
            # builds move mm with it).
            # ($dotTeams is set above the mm loop since 27 Sep 2026: the '9q' capture's minimap records use it)
            foreach ($tm in ($teams | Sort-Object { $_.id })) {
                if ($tm.s -lt 0.2 -or $dotTeams -notcontains $tm.id) { continue }   # only the content team(s) the marker names (dotteams=)
                $core = $(if ($rows2.ContainsKey($tm.id)) { $rows2[$tm.id].core } else { New-Object 'System.Collections.Generic.HashSet[int]' })
                $seen = New-Object 'System.Collections.Generic.HashSet[int]'; $boxes = @()
                foreach ($start in $core) {
                    if ($seen.Contains($start)) { continue }
                    $stack = New-Object 'System.Collections.Generic.Stack[int]'; $stack.Push($start); [void]$seen.Add($start)
                    $x0 = 99999; $y0 = 99999; $x1 = -1; $y1 = -1; $cnt = 0
                    while ($stack.Count -gt 0) {
                        $cur = $stack.Pop(); $cnt++
                        $cy = [int][Math]::Floor($cur / 4096); $cxx = $cur - $cy * 4096
                        if ($cxx -lt $x0) { $x0 = $cxx }; if ($cxx -gt $x1) { $x1 = $cxx }; if ($cy -lt $y0) { $y0 = $cy }; if ($cy -gt $y1) { $y1 = $cy }
                        foreach ($nb in @(($cur + 1), ($cur - 1), ($cur + 4096), ($cur - 4096))) { if ($core.Contains($nb) -and -not $seen.Contains($nb)) { [void]$seen.Add($nb); $stack.Push($nb) } }
                    }
                    if ($cnt -ge 1) { $boxes += ("{0}x{1}" -f ($x1 - $x0 + 1), ($y1 - $y0 + 1)) }   # every exact-colour blob
                }
                $out += ("dots {0} {1} {2}" -f $tm.id, $boxes.Count, (($boxes | Sort-Object { [int]($_ -split 'x')[0] }, { [int]($_ -split 'x')[1] }) -join ','))
            }
        }
        if ($f.ContainsKey('playerlist') -and $f['playerlist'] -match '^(\d+),(\d+),(\d+),(\d+)$') {
            $lx = [int]$Matches[1]; $ly = [int]$Matches[2]; $lw = [int]$Matches[3]; $lh = [int]$Matches[4]
            $rows = @(); $inRow = $false; $y0 = 0; $acc = 0
            for ($yy = $ly; $yy -lt [Math]::Min($ly + $lh, $img.h); $yy++) {
                $bright = 0
                for ($xx = $lx; $xx -lt [Math]::Min($lx + $lw, $img.w); $xx++) {
                    $o = $yy * $stride + $xx * 4
                    $v = [Math]::Max([int]$px[$o + 2], [Math]::Max([int]$px[$o + 1], [int]$px[$o]))
                    if ($v -ge 191) { $bright++ }
                }
                if ($bright -ge 3) { if (-not $inRow) { $inRow = $true; $y0 = $yy; $acc = 0 }; $acc += $bright }
                elseif ($inRow) { $rows += @{ y0 = $y0; y1 = ($yy - 1); n = $acc }; $inRow = $false }
            }
            if ($inRow) { $rows += @{ y0 = $y0; y1 = ($ly + $lh - 1); n = $acc } }
            $out += ("rows {0}" -f $rows.Count)
            foreach ($rw in $rows) { $out += ("row {0} {1} {2}" -f $rw.y0, $rw.y1, $rw.n) }
            # the roster names, each found or missing in the OCR text (measured 16 Sep 2026: the raw OCR lines flap
            # in their extras - a stray dash, the spectator count read as a lone digit - while the names themselves
            # read the same; so the record is per name, the operator's formulation). Match rule: both sides
            # lower-cased, non-alphanumerics dropped, and the OCR confusables l/I/1 folded to one letter.
            $ocr = Ocr-Region $png $lx $ly $lw $lh
            $ocrText = (($ocr | Where-Object { $_ -like 'ocr *' }) -replace '^ocr ', '') -join ' '
            $fold = { param($s) (($s.ToLower() -replace '[^a-z0-9]', '') -replace '[l1]', 'i') }
            $hay = & $fold $ocrText
            if ($f.ContainsKey('names')) {
                foreach ($nm in ($f['names'] -split ';')) {
                    if (-not $nm) { continue }
                    $needle = & $fold $nm
                    $out += ("name {0} {1}" -f $nm, $(if ($needle -and $hay.Contains($needle)) { 'found' } else { 'missing' }))
                }
            } else { $out += 'name-UNAVAILABLE the marker carried no roster' }
            $unavail = @($ocr | Where-Object { $_ -like 'ocr-UNAVAILABLE*' })
            if ($unavail.Count -gt 0) { $out += $unavail }
        }
        if ($f.ContainsKey('menu') -and $f['menu'] -match '^(\d+),(\d+),(\d+),(\d+)$') {
            # B13 / N02 (25 Sep 2026, the player leg): the grid menu's cell of the queued bot, 96 x 96 around the point the
            # widget found by hovering: every line the OCR reads there (the queue number and the quota text the stock
            # widget draws), 'menuocr <line>'; 'menuocr none' when it reads nothing
            $mx = [int]$Matches[1]; $my = [int]$Matches[2]; $mw = [int]$Matches[3]; $mh = [int]$Matches[4]
            $mocr = Ocr-Region $png $mx $my $mw $mh
            $mlines = @($mocr | Where-Object { $_ -like 'ocr *' })
            if ($mlines.Count -eq 0) { $out += 'menuocr none' } else { foreach ($ml in $mlines) { $out += ('menu' + $ml) } }
            # B13, fourth form (25 Sep 2026): the queue number the stock widget draws at the cell's top-left (light green,
            # 190/255/190, gui_gridmenu.lua:2250) - the OCR does not read a lone digit on the picture, so its pixels are
            # counted: hue within 20 degrees of 120, saturation >= 0.15, value >= 0.65 ('menu green <n>')
            $mgreen = 0
            for ($yy = $my; $yy -lt [Math]::Min($my + $mh, $img.h); $yy++) {
                for ($xx = $mx; $xx -lt [Math]::Min($mx + $mw, $img.w); $xx++) {
                    $o = $yy * $stride + $xx * 4
                    $hsv = Get-Hsv ([int]$px[$o + 2]) ([int]$px[$o + 1]) ([int]$px[$o])
                    if ($hsv[1] -ge 0.15 -and $hsv[2] -ge 0.65 -and (Hue-Dist $hsv[0] 120.0) -le 20.0) { $mgreen++ }
                }
            }
            $out += ("menu green {0}" -f $mgreen)
            $munavail = @($mocr | Where-Object { $_ -like 'ocr-UNAVAILABLE*' })
            if ($munavail.Count -gt 0) { $out += $munavail }
        }
        if ($f.ContainsKey('box') -and $f['box'] -match '^(\d+),(\d+),(\d+),(\d+)$') {
            # B17 / N07 (25 Sep 2026, the player leg): the ghost site's box on the held frame - distinct colours at four bits
            # a channel, saturated pixels (saturation >= 0.6, value >= 0.4) and pixels lit above black (max channel >= 40):
            # the raw values of the paused frame ('box colours', 'box lit'; 'box sat' until 25 Sep 2026, see below)
            $qx0 = [int]$Matches[1]; $qy0 = [int]$Matches[2]; $qx1 = $qx0 + [int]$Matches[3]; $qy1 = $qy0 + [int]$Matches[4]
            $qcols = New-Object 'System.Collections.Generic.HashSet[int]'; $qsat = 0; $qlit = 0
            for ($yy = $qy0; $yy -lt [Math]::Min($qy1, $img.h); $yy++) {
                for ($xx = $qx0; $xx -lt [Math]::Min($qx1, $img.w); $xx++) {
                    $o = $yy * $stride + $xx * 4
                    $r = [int]$px[$o + 2]; $gg = [int]$px[$o + 1]; $b = [int]$px[$o]
                    [void]$qcols.Add((($r -shr 4) * 256) + (($gg -shr 4) * 16) + ($b -shr 4))
                    $hsv = Get-Hsv $r $gg $b
                    if ($hsv[1] -ge 0.6 -and $hsv[2] -ge 0.4) { $qsat++ }
                    if ([Math]::Max($r, [Math]::Max($gg, $b)) -ge 40) { $qlit++ }
                }
            }
            # 25 Sep 2026: 'box sat' dropped (see the 'plghost' note below: it flapped on the in-LOS per-draw noise)
            $out += ("box colours {0}" -f $qcols.Count); $out += ("box lit {0}" -f $qlit)
        }
        if ($name -eq 'endgraph') {
            # B18 / N08 (25 Sep 2026): the engine's end-game graph box (CEndGameBox: box.x1/y1/x2/y2 = 0.14/0.1/0.86/0.8 of
            # the view, GL coordinates from the bottom) on the held frame: the count of distinct colours at four bits a
            # channel and the count of saturated pixels (saturation >= 0.6, value >= 0.4) inside that rectangle - the raw
            # values of the paused frame. A graph texture that never came to be (built without a GL context) changes both.
            # (25 Sep 2026, pin b11c: the top edge at 0.25 of the height, not 0.2 - the stock console's chat line, '(s)
            # ChkRunner: chkora:chat' from the 8x message of 572 with its saturated blue name, sits at rows 115-130 and
            # FADES on the wall clock: still up at a baseline's hold, gone after a paused check's suspensions - 'sat'
            # 1806 against 1520 with the graph itself the same. The box's tabs, list and graph lie below row 150.)
            # (26 Sep 2026, pin b11d: the bottom edge at 0.75 of the height, not 0.9 - the stock 'Battle Paused' / 'Battle
            # Resumed' lines at x 245-300 from row 460 down are wall clock in number and fade: 'sat' 1425 against 1464
            # with the graph the same; the axis labels, 'Exit' and 'Log scale' below row 450 are not measured.)
            # (5 Oct 2026, the operator: 'endgraph colours' removed - it never caught B18, 'paper' does, and one pixel on a
            # four-bit edge flipped it: mm3-lua-uniform-first-value-kept 159 / 158 across the kept sweeps, (160,159,208) on the
            # 'Team stats' tab)
            $bx0 = [int]($img.w * 0.14); $bx1 = [int]($img.w * 0.86); $by0 = [int]($img.h * 0.25); $by1 = [int]($img.h * 0.75)
            $sat = 0
            for ($yy = $by0; $yy -lt [Math]::Min($by1, $img.h); $yy++) {
                for ($xx = $bx0; $xx -lt [Math]::Min($bx1, $img.w); $xx++) {
                    $o = $yy * $stride + $xx * 4
                    $r = [int]$px[$o + 2]; $gg = [int]$px[$o + 1]; $b = [int]$px[$o]
                    $hsv = Get-Hsv $r $gg $b
                    if ($hsv[1] -ge 0.6 -and $hsv[2] -ge 0.4) { $sat++ }
                }
            }
            $out += ("endgraph sat {0}" -f $sat)
            # B18, fifth form (25 Sep 2026): MEASURED against the B18 build (run 20260925-191945-check) - its capture shows
            # the graph area flat black (the texture never came to be) while both counts above stayed at the pin's 188 and
            # 1841: the graph paper's grey lines fall into the same four-bit bins as the black behind them and are
            # unsaturated. So the paper itself: inside the graph's inner area (x 0.30-0.82, y 0.29-0.80 of the window from
            # the top, read off the captures) the count of pixels lit above black (max channel >= 40 of 255) - 1724 on the
            # pin's capture, 713 on the build's (the axis and its labels alone).
            # (27 Sep 2026, pin b3f: the bottom edge at 0.75 of the height, not 0.80 - the same stock 'Battle Paused' / 'Battle
            # Resumed' lines that moved the sat box's edge on 26 Sep sit at rows 462-479, x 247-308, inside the old paper box,
            # and fade on the wall clock: pin b3e's plain check read 1955 / 1841 / 1727 across the three captures of ONE held
            # frame (cap-DISAGREE, run 20260927-012823-check; its baseline 1841 / 1727 / 1727 had chosen 1727 by the agreeing
            # pair). At 0.75 every capture of both runs reads 1307 and the B18 build's capture (20260925-191945-check) 421.)
            $gx0 = [int]($img.w * 0.30); $gx1 = [int]($img.w * 0.82); $gy0 = [int]($img.h * 0.29); $gy1 = [int]($img.h * 0.75)
            $lit = 0
            for ($yy = $gy0; $yy -lt [Math]::Min($gy1, $img.h); $yy++) {
                for ($xx = $gx0; $xx -lt [Math]::Min($gx1, $img.w); $xx++) {
                    $o = $yy * $stride + $xx * 4
                    $v = [Math]::Max([int]$px[$o + 2], [Math]::Max([int]$px[$o + 1], [int]$px[$o]))
                    if ($v -ge 40) { $lit++ }
                }
            }
            $out += ("endgraph paper {0}" -f $lit)
        }
        if ($name -eq 'plghost' -or $name -eq 'plghost2') {
            # B17 / N07 (25 Sep 2026, the player leg, third form of the record): the ghost site on the held frame. The
            # stock ghost is drawn GREY (a dark desaturated model with a red dot of team colour a few pixels wide), so the
            # red-blob measure of '9r' cannot see it; and an in-LOS capture carries a per-draw noise of one or two units a
            # channel over most of the image (MEASURED: three readings of one held frame gave 'box sat' 3 / 2 / 2 with the
            # threshold 0.6 inside the terrain's own saturation range), so no count at a threshold in the data's range can
            # be the record. Here: pixels with saturation <= 0.2 and value 0.08-0.75 (the ghost ~900 of them in its box;
            # the in-LOS terrain's few low-saturation pixels are brighter than 0.75, as is the stock pause text), over x
            # 230-599 (the stock left panel ends near x 215) and y 100-499, grouped into 4-connected blobs of twenty or
            # more, each blob's centroid labelled to the nearest anchor within 60 px (A the site, from the marker) else
            # X; the record is the sorted set of labels seen. Healthy: 'ghost plghost at A' (the ghost drawn at the site
            # out of LOS), 'ghost plghost2 at none' (retired at the reveal); a retired ghost relisted keeps A.
            # (25 Sep 2026, pin b11: the region is x 300-599 / y 100-449 - the stock 'Battle Paused' / 'Battle Resumed'
            # lines at x 245-300 from row 460 down made grey blobs of 15-28 px whose number is wall clock.)
            $anch = @{}
            if ($f.ContainsKey('anchors')) { foreach ($an in ($f['anchors'] -split ';')) { if ($an -match '^([A-Z]):(-?\d+),(-?\d+)$') { $anch[$Matches[1]] = @([int]$Matches[2], [int]$Matches[3]) } } }
            if ($anch.ContainsKey('A')) {
                $core = New-Object 'System.Collections.Generic.HashSet[int]'
                for ($yy = 100; $yy -lt [Math]::Min(450, $img.h); $yy++) {
                    for ($xx = 300; $xx -lt [Math]::Min(600, $img.w); $xx++) {
                        $o = $yy * $stride + $xx * 4
                        $hsv = Get-Hsv ([int]$px[$o + 2]) ([int]$px[$o + 1]) ([int]$px[$o])
                        if ($hsv[1] -le 0.2 -and $hsv[2] -ge 0.08 -and $hsv[2] -le 0.75) { [void]$core.Add($yy * 4096 + $xx) }
                    }
                }
                $seen = New-Object 'System.Collections.Generic.HashSet[int]'; $labels = @{}
                foreach ($start in $core) {
                    if ($seen.Contains($start)) { continue }
                    $stack = New-Object 'System.Collections.Generic.Stack[int]'; $stack.Push($start); [void]$seen.Add($start)
                    $cnt = 0; $sx = 0.0; $sy = 0.0
                    while ($stack.Count -gt 0) {
                        $cur = $stack.Pop(); $cnt++
                        $cy = [int][Math]::Floor($cur / 4096); $cxx = $cur - $cy * 4096; $sx += $cxx; $sy += $cy
                        foreach ($nb in @(($cur + 1), ($cur - 1), ($cur + 4096), ($cur - 4096))) { if ($core.Contains($nb) -and -not $seen.Contains($nb)) { [void]$seen.Add($nb); $stack.Push($nb) } }
                    }
                    if ($cnt -lt 20) { continue }
                    $bx = $sx / $cnt; $by = $sy / $cnt; $best = 'X'; $bestD = 60.0
                    foreach ($lb in ($anch.Keys | Sort-Object)) {
                        $d = [Math]::Sqrt(($bx - $anch[$lb][0]) * ($bx - $anch[$lb][0]) + ($by - $anch[$lb][1]) * ($by - $anch[$lb][1]))
                        if ($d -lt $bestD) { $bestD = $d; $best = $lb }
                    }
                    $labels[$best] = $true
                }
                $out += ("ghost {0} at {1}" -f $name, $(if ($labels.Count -gt 0) { (($labels.Keys | Sort-Object) -join ',') } else { 'none' }))
            } else { $out += 'ghost-UNAVAILABLE no anchors in the marker' }
        }
        if ($name -eq '9r' -or $name -eq 'n04' -or $name -eq 'n04kill') {
            # 'n04kill' (review row 79, 30 Sep 2026): the capture between the kill step and the deletion step, the same measure
            # 'n04' (B15, 25 Sep 2026): the fourth capture of the 9q hold, after the 9r unit was killed reclaimed in a
            # third single step, the camera went away and back, and a fourth step deleted it: the same measure over the
            # same anchors. Healthy: 'view n04 at C' (the reference alone); a row re-added for the dead unit and never
            # dropped at its deletion draws an image at A.
            # '9r' (B22, 24 Sep 2026): the second capture of the 9q hold, after a second single step that created a
            # team-1 unit at E (anchors A=M=B) with a static reference at F (C=N=D). The 9q measure cannot serve here:
            # its y-median halves classified by NEAREST X read 'A' from the reference alone when the new unit was
            # missing (measured against a build that draws a new unit from a stale origin transform). Here: the red
            # pixels of the central 400x400 (the 9q hue test), grouped into 4-connected blobs of 6 pixels or more,
            # each blob's centroid classified to the nearest of A and C in two dimensions within 60 px (else 'X');
            # the record is the sorted set of labels seen. Healthy: 'view 9r at A,C'; a unit drawn collapsed, at the
            # origin or halfway to it leaves 'C'; one drawn off its spot adds 'X'.
            # 5 Oct 2026 (the operator: the 9q hold's view record is a wrapper defect - 'A,C,X' in sweeps 5 and 7, 'A,C' in 3, 4
            # and 6 with the camera, units and anchors identical; the X is red desert ground round 596,140 on the 0.6 saturation
            # cut, so render noise decided it): a blob counts only when it holds a class pixel within $RedCoreH (6) degrees of team
            # 1's hue - its core. Hue, not saturation: under c2shield's shield, whose brightness changes over time, the unit at
            # c2terrain's C shows saturation 0.61-0.69 at hue 0.3-2.6 (the operator, 5 Oct 2026: the photo check must read it).
            # MEASURED over every kept sweep capture with a red measure (5024, 18 Sep - 5 Oct 2026): every label's blob holds a
            # pixel within 2 degrees; the desert-ground blobs that made an X (mm3-lua-uniform-first-value-kept, 9r / n04 /
            # n04kill, 372,176 and 596,140) hold none nearer than 9.75 degrees; no label lies between. The same rule in every
            # red-class measure (the c2 views, 9q; the c2icons minimap took colour closeness on 6 Oct 2026, see there).
            $t1 = $teams | Where-Object { $_.id -eq 1 } | Select-Object -First 1
            $anch = @{}
            if ($f.ContainsKey('anchors')) { foreach ($an in ($f['anchors'] -split ';')) { if ($an -match '^([A-Z]):(-?\d+),(-?\d+)$') { $anch[$Matches[1]] = @([int]$Matches[2], [int]$Matches[3]) } } }
            if ($null -ne $t1 -and $anch.ContainsKey('A') -and $anch.ContainsKey('C')) {
                $cx0 = [int]($img.w / 2) - 200; $cy0 = [int]($img.h / 2) - 200
                $core = New-Object 'System.Collections.Generic.HashSet[int]'; $redCore = New-Object 'System.Collections.Generic.HashSet[int]'
                for ($yy = $cy0; $yy -lt [Math]::Min($cy0 + 400, $img.h); $yy++) {
                    for ($xx = $cx0; $xx -lt [Math]::Min($cx0 + 400, $img.w); $xx++) {
                        $o = $yy * $stride + $xx * 4
                        $hsv = Get-Hsv ([int]$px[$o + 2]) ([int]$px[$o + 1]) ([int]$px[$o])
                        $hd = Hue-Dist $hsv[0] $t1.h
                        if ($hsv[1] -ge 0.6 -and $hsv[2] -ge 0.4 -and $hd -le 14.0) {
                            [void]$core.Add($yy * 4096 + $xx)
                            if ($hd -le $RedCoreH) { [void]$redCore.Add($yy * 4096 + $xx) }
                        }
                    }
                }
                $seen = New-Object 'System.Collections.Generic.HashSet[int]'; $labels = @{}
                foreach ($start in $core) {
                    if ($seen.Contains($start)) { continue }
                    $stack = New-Object 'System.Collections.Generic.Stack[int]'; $stack.Push($start); [void]$seen.Add($start)
                    $cnt = 0; $sx = 0.0; $sy = 0.0; $hasCore = $false
                    while ($stack.Count -gt 0) {
                        $cur = $stack.Pop(); $cnt++
                        if ($redCore.Contains($cur)) { $hasCore = $true }
                        $cy = [int][Math]::Floor($cur / 4096); $cxx = $cur - $cy * 4096; $sx += $cxx; $sy += $cy
                        foreach ($nb in @(($cur + 1), ($cur - 1), ($cur + 4096), ($cur - 4096))) { if ($core.Contains($nb) -and -not $seen.Contains($nb)) { [void]$seen.Add($nb); $stack.Push($nb) } }
                    }
                    if ($cnt -lt 6 -or -not $hasCore) { continue }
                    $bx = $sx / $cnt; $by = $sy / $cnt; $best = 'X'; $bestD = 60.0
                    foreach ($lb in @('A', 'C')) {
                        $d = [Math]::Sqrt(($bx - $anch[$lb][0]) * ($bx - $anch[$lb][0]) + ($by - $anch[$lb][1]) * ($by - $anch[$lb][1]))
                        if ($d -lt $bestD) { $bestD = $d; $best = $lb }
                    }
                    $labels[$best] = $true
                }
                $out += ("view {0} at {1}" -f $name, $(if ($labels.Count -gt 0) { (($labels.Keys | Sort-Object) -join ',') } else { 'none' }))
            } else { $out += 'view-UNAVAILABLE no team-1 colour or anchors in the marker' }
            # 26 Sep 2026 (F10 / B22): the wreck created in the same stepped frame, 100 north of E (anchor G): the grey pixels of
            # the central 400x400 (saturation <= 0.25, value 0.3-0.8), 4-connected blobs of twenty, each labelled to G within 60 px
            # else X; 'wreck 9r at <labels>' (healthy: G; a wreck drawn collapsed or toward the origin leaves 'none' or 'X')
            if ($name -eq '9r' -and $anch.ContainsKey('G')) {
                $gx0 = [int]($img.w / 2) - 200; $gy0 = [int]($img.h / 2) - 200
                $grey = New-Object 'System.Collections.Generic.HashSet[int]'
                for ($yy = $gy0; $yy -lt [Math]::Min($gy0 + 400, $img.h); $yy++) {
                    for ($xx = $gx0; $xx -lt [Math]::Min($gx0 + 400, $img.w); $xx++) {
                        $o = $yy * $stride + $xx * 4
                        $hsv = Get-Hsv ([int]$px[$o + 2]) ([int]$px[$o + 1]) ([int]$px[$o])
                        if ($hsv[1] -le 0.25 -and $hsv[2] -ge 0.3 -and $hsv[2] -le 0.8) { [void]$grey.Add($yy * 4096 + $xx) }
                    }
                }
                $seen = New-Object 'System.Collections.Generic.HashSet[int]'; $wl = @{}
                foreach ($start in $grey) {
                    if ($seen.Contains($start)) { continue }
                    $stack = New-Object 'System.Collections.Generic.Stack[int]'; $stack.Push($start); [void]$seen.Add($start)
                    $cnt = 0; $sx = 0.0; $sy = 0.0
                    while ($stack.Count -gt 0) {
                        $cur = $stack.Pop(); $cnt++
                        $cy = [int][Math]::Floor($cur / 4096); $cxx = $cur - $cy * 4096; $sx += $cxx; $sy += $cy
                        foreach ($nb in @(($cur + 1), ($cur - 1), ($cur + 4096), ($cur - 4096))) { if ($grey.Contains($nb) -and -not $seen.Contains($nb)) { [void]$seen.Add($nb); $stack.Push($nb) } }
                    }
                    if ($cnt -lt 20) { continue }
                    $bx = $sx / $cnt; $by = $sy / $cnt
                    $d = [Math]::Sqrt(($bx - $anch['G'][0]) * ($bx - $anch['G'][0]) + ($by - $anch['G'][1]) * ($by - $anch['G'][1]))
                    if ($d -lt 60.0) { $wl['G'] = $true }   # (labels among G only: the plateau's own grey patches are not the record)
                }
                $out += ("wreck {0} at {1}" -f $name, $(if ($wl.Count -gt 0) { (($wl.Keys | Sort-Object) -join ',') } else { 'none' }))
            }
        }
        if ($name -like 'c2*') {
            # B11 / C2-VIEW (25 Sep 2026, gui2): the seven component captures, measured on the '9r' pattern - pixels of
            # a colour class in the central 400x400 grouped into 4-connected blobs, each blob's centroid labelled to the
            # nearest game-projected anchor within 60 px else X, the record the sorted set of labels seen. Classes:
            # 'red' (the team-1 colour as in 9q: saturation >= 0.6, value >= 0.4, hue within 14 degrees; blobs of six),
            # 'plate' (30 Sep 2026, review row 61: hue within 20 degrees of 240, saturation >= 0.6, value <= $PlateVMax - the
            # stock AO plate's core ring on the flat (0, 0, 0.5) ground the widget shows under the plate hold's content, seen
            # straight from above round the armllt's footprint; the ring reads 0.21-0.27, the ground beside it 0.31-0.34 with
            # specks down to 0.255, the model's black parts and the pause text are unsaturated; blobs of $PlateBlob, above every
            # speck and under the ring's own). The 'dark' class it replaces - value <= 0.3 - read the
            # model's shadow and black parts, never the plate: its darkening of the strip's sand is 3-16 %, MEASURED
            # 30 Sep 2026 as the base-to-fault pixel ratio of runs-v3/20260930-200752-check). Lines:
            # 'view <name> at <labels>' for every capture but the icon hold (the model), 'plate c2plate at ...', and for the icon hold
            # 'icon c2icons A <w>x<h>' - the red blob nearest A, its bounding box rounded up to eights (the default radar
            # icon against the typed one), or 'none'. Healthy: c2root A; c2plate view A / plate A (a unit drawn at c2plate's C,
            # below the square, reads 'view c2plate at none' and 'plate c2plate at none'); c2select A (ring and
            # model together); c2select2 A; c2shield A; c2terrain C (A hidden behind the wall); c2icons the default
            # icon's box.
            # 30 Sep 2026 (review row 62, the operator's answer 17): the selection graphic drawn for the selection that follows the
            # unit is Attack Range GL4's nano (build-range) ring of the selected armck (gui_attackrange_gl4.lua, colorConfig.nano
            # {0.24, 1.0, 0.2, 0.60}: hue 104-120, saturation 0.66-0.82, value 0.73-0.91 MEASURED on the healthy c2select capture,
            # the terrain under it hue 50-70 at value 0.2-0.3); its centre is the engine's per-unit uniform drawPos
            # (weapon_range_rings_unified_gl4.vert.glsl:232, filled every draw from the unit's drawn position, ModelDrawerData.h:213),
            # the instance pushed at selection and popped when Spring.GetSelectedUnits no longer holds the unit (read every third
            # frame). 'ring <name> at <label>' for c2select and c2select2: the 'green' class (hue within 24 degrees of 118,
            # saturation >= 0.5, value >= 0.6) in blobs of six, the centre of their union box labelled among A and B within 60 px
            # (else X), 'none' without a blob. Healthy: c2select A, c2select2 none.
            # 30 Sep 2026 (review row 59, the operator's answer 18): the minimap's unit icons at the icon hold - 'minimap c2icons
            # classes <set>': the green (team 2) and red (team 1) icons over the minimap region (x 0-191, y 0-191 of the 800x600
            # view) - by colour closeness since 6 Oct 2026 (below; blobs of six of colour cuts until then) - the classes present or
            # 'none'. Healthy: none (MEASURED on three captures of 30 Sep 2026: red 0, green 0 pixels); the build's capture of
            # the 27 Sep sweep: red 191, green 74 pixels.
            $anch = @{}
            if ($f.ContainsKey('anchors')) { foreach ($an in ($f['anchors'] -split ';')) { if ($an -match '^([A-Z]):(-?\d+),(-?\d+)$') { $anch[$Matches[1]] = @([int]$Matches[2], [int]$Matches[3]) } } }
            $cx0 = [int]($img.w / 2) - 200; $cy0 = [int]($img.h / 2) - 200
            $t1 = $teams | Where-Object { $_.id -eq 1 } | Select-Object -First 1
            # one pass over the region classifies every pixel into the three cores at once (the per-pixel HSV is the cost).
            # The square ends at row 450, not 500: the stock 'Battle Paused' / 'Battle Resumed' lines sit at x 245-300 from
            # row 460 down, their number and fade wall clock (MEASURED, pin b11); every anchor lies in rows 119-403 but c2plate's C
            # (z + 200), at row 481 below the square (5 Oct 2026).
            # (5 Oct 2026: 'redCore' - the red class's core pixels; a red blob counts only when it holds one, the 9r rule above)
            $c2cores = @{ red = (New-Object 'System.Collections.Generic.HashSet[int]'); redCore = (New-Object 'System.Collections.Generic.HashSet[int]'); plate = (New-Object 'System.Collections.Generic.HashSet[int]'); bright = (New-Object 'System.Collections.Generic.HashSet[int]'); green = (New-Object 'System.Collections.Generic.HashSet[int]') }
            for ($yy = $cy0; $yy -lt [Math]::Min($cy0 + 350, $img.h); $yy++) {
                for ($xx = $cx0; $xx -lt [Math]::Min($cx0 + 400, $img.w); $xx++) {
                    $o = $yy * $stride + $xx * 4
                    $hsv = Get-Hsv ([int]$px[$o + 2]) ([int]$px[$o + 1]) ([int]$px[$o])
                    $key = $yy * 4096 + $xx
                    if ($null -ne $t1) {
                        $hd = Hue-Dist $hsv[0] $t1.h
                        if ($hsv[1] -ge 0.6 -and $hsv[2] -ge 0.4 -and $hd -le 14.0) {
                            [void]$c2cores['red'].Add($key)
                            if ($hd -le $RedCoreH) { [void]$c2cores['redCore'].Add($key) }
                        }
                    }
                    if ($name -eq 'c2plate' -and $hsv[1] -ge 0.6 -and $hsv[2] -le $PlateVMax -and (Hue-Dist $hsv[0] 240.0) -le 20.0) { [void]$c2cores['plate'].Add($key) }
                    # 'bright' (value >= 0.85, saturation <= 0.3): the engine's unit icons under a spectator's view with full
                    # view off - a radar-only unit's default icon is a white ring (MEASURED 25 Sep 2026, solo 20260925-222702)
                    # (fifth form: 0.7 / 0.35 - at 0.85 the ring read as fragments of eight pixels)
                    if ($hsv[2] -ge 0.7 -and $hsv[1] -le 0.35) { [void]$c2cores['bright'].Add($key) }
                    if ($hsv[2] -ge 0.6 -and $hsv[1] -ge 0.5 -and (Hue-Dist $hsv[0] 118.0) -le 24.0) { [void]$c2cores['green'].Add($key) }   # the nano ring (row 62)
                }
            }
            # ($coreKind: a blob counts only when it holds a pixel of that core - 'redCore' for the red class, 5 Oct 2026)
            function C2-Blobs([string]$kind, [int]$minSize, [string]$coreKind = '') {
                $core = $c2cores[$kind]; $coreSet = $null; if ($coreKind) { $coreSet = $c2cores[$coreKind] }   # (a plain assignment: $(...) would unroll the set)
                $seen = New-Object 'System.Collections.Generic.HashSet[int]'; $blobs = @()
                foreach ($start in $core) {
                    if ($seen.Contains($start)) { continue }
                    $stack = New-Object 'System.Collections.Generic.Stack[int]'; $stack.Push($start); [void]$seen.Add($start)
                    $cnt = 0; $sx = 0.0; $sy = 0.0; $bx0 = 99999; $by0 = 99999; $bx1 = -1; $by1 = -1; $hasCore = ($null -eq $coreSet)
                    while ($stack.Count -gt 0) {
                        $cur = $stack.Pop(); $cnt++
                        if (-not $hasCore -and $coreSet.Contains($cur)) { $hasCore = $true }
                        $cy = [int][Math]::Floor($cur / 4096); $cxx = $cur - $cy * 4096; $sx += $cxx; $sy += $cy
                        if ($cxx -lt $bx0) { $bx0 = $cxx }; if ($cxx -gt $bx1) { $bx1 = $cxx }; if ($cy -lt $by0) { $by0 = $cy }; if ($cy -gt $by1) { $by1 = $cy }
                        foreach ($nb in @(($cur + 1), ($cur - 1), ($cur + 4096), ($cur - 4096))) { if ($core.Contains($nb) -and -not $seen.Contains($nb)) { [void]$seen.Add($nb); $stack.Push($nb) } }
                    }
                    if ($cnt -lt $minSize -or -not $hasCore) { continue }
                    $blobs += ,@{ cnt = $cnt; cx = ($sx / $cnt); cy = ($sy / $cnt); w = ($bx1 - $bx0 + 1); h = ($by1 - $by0 + 1) }
                }
                return ,$blobs
            }
            # (26 Sep 2026) the labels among a given set of anchors only - a blob near no anchor of the set is ignored, not 'X'
            function C2-LabelsAmong($blobs, [string[]]$keys) {
                $labels = @{}
                foreach ($bl in @($blobs)) {
                    if ($null -eq $bl) { continue }
                    $best = $null; $bestD = 60.0
                    foreach ($lb in $keys) {
                        if (-not $anch.ContainsKey($lb)) { continue }
                        $d = [Math]::Sqrt(($bl.cx - $anch[$lb][0]) * ($bl.cx - $anch[$lb][0]) + ($bl.cy - $anch[$lb][1]) * ($bl.cy - $anch[$lb][1]))
                        if ($d -lt $bestD) { $bestD = $d; $best = $lb }
                    }
                    if ($null -ne $best) { $labels[$best] = $true }
                }
                if ($labels.Count -gt 0) { return (($labels.Keys | Sort-Object) -join ',') } else { return 'none' }
            }
            function C2-Labels($blobs) {
                $labels = @{}
                foreach ($bl in @($blobs)) {
                    if ($null -eq $bl) { continue }
                    $best = 'X'; $bestD = 60.0
                    foreach ($lb in ($anch.Keys | Sort-Object)) {
                        $d = [Math]::Sqrt(($bl.cx - $anch[$lb][0]) * ($bl.cx - $anch[$lb][0]) + ($bl.cy - $anch[$lb][1]) * ($bl.cy - $anch[$lb][1]))
                        if ($d -lt $bestD) { $bestD = $d; $best = $lb }
                    }
                    $labels[$best] = $true
                }
                if ($labels.Count -gt 0) { return (($labels.Keys | Sort-Object) -join ',') } else { return 'none' }
            }
            if ($anch.ContainsKey('A')) {
                if ($name -ne 'c2icons' -and $name -ne 'c2selfd' -and $name -ne 'c2selfd2') { $out += ("view {0} at {1}" -f $name, (C2-Labels (C2-Blobs 'red' 6 'redCore'))) }
                if ($name -eq 'c2select' -or $name -eq 'c2select2') {
                    # review row 62 (30 Sep 2026): the nano ring's union box centre, labelled among A and B (see above)
                    $rb = C2-Blobs 'green' 6; $rb = @($rb); $ring = 'none'   # (the ',$blobs' return taken into a variable first: @(C2-Blobs ...) is one element)
                    if ($rb.Count -gt 0) {
                        $ux0 = 99999; $uy0 = 99999; $ux1 = -1; $uy1 = -1
                        foreach ($bl in $rb) { $x0 = $bl.cx - ($bl.w - 1) / 2.0; $x1 = $x0 + $bl.w - 1; $y0 = $bl.cy - ($bl.h - 1) / 2.0; $y1 = $y0 + $bl.h - 1; if ($x0 -lt $ux0) { $ux0 = $x0 }; if ($x1 -gt $ux1) { $ux1 = $x1 }; if ($y0 -lt $uy0) { $uy0 = $y0 }; if ($y1 -gt $uy1) { $uy1 = $y1 } }
                        $ring = C2-LabelsAmong @(@{ cnt = 1; cx = (($ux0 + $ux1) / 2.0); cy = (($uy0 + $uy1) / 2.0); w = 1; h = 1 }) @('A', 'B')
                        if ($ring -eq 'none') { $ring = 'X' }
                    }
                    $out += ("ring {0} at {1}" -f $name, $ring)
                }
                if ($name -eq 'c2icons') {
                    # review row 59 (30 Sep 2026): the minimap's icons - the green and red classes over x 0-191, y 0-191 (see above)
                    # (6 Oct 2026, the operator: by colour closeness, as a paint program's magic wand - a pixel belongs to team 2's
                    # icons when its largest channel difference from 9,186,6 is at most $IconTol (28), to team 1's from 204,12,4; a
                    # class is present when any pixel is. The colour cuts and 6-pixel blobs before flipped the green class with the
                    # icons' sub-pixel placement: C2-view-player-changed-icons-not-refreshed read 'red' in sweep 5, 'green,red' in
                    # the others. MEASURED over every kept c2icons capture (348, 18 Sep - 5 Oct 2026): the icons are drawn in the
                    # team colours x 0.8 (team 1 255,16,5, team 2 12,233,8 - where the 0.8 comes from is not established); every
                    # icon holds a pixel within 1 of its colour; the nearest other pixel of any capture lies 63 (team 1) / 56 (team
                    # 2) away; the selection's pieces joined within 2 px are team 1's 8 and team 2's 13 icons in each of the 8
                    # broken-build captures, none in the 340 others; the start cluster's dark red commander (127,10,4, one of
                    # teams 3-11) is not selected.)
                    $mmClasses = @()
                    foreach ($ic in @(@('green', 9, 186, 6), @('red', 204, 12, 4))) {
                        $hit = $false
                        for ($yy = 0; $yy -lt [Math]::Min(192, $img.h) -and -not $hit; $yy++) {
                            for ($xx = 0; $xx -lt [Math]::Min(192, $img.w); $xx++) {
                                $o = $yy * $stride + $xx * 4
                                $dr = [Math]::Abs([int]$px[$o + 2] - $ic[1]); $dg = [Math]::Abs([int]$px[$o + 1] - $ic[2]); $db = [Math]::Abs([int]$px[$o] - $ic[3])
                                if ([Math]::Max($dr, [Math]::Max($dg, $db)) -le $IconTol) { $hit = $true; break }
                            }
                        }
                        if ($hit) { $mmClasses += $ic[0] }
                    }
                    $out += ("minimap {0} classes {1}" -f $name, $(if ($mmClasses.Count -gt 0) { $mmClasses -join ',' } else { 'none' }))
                }
                # 26 Sep 2026: the self-destruct icon holds
                # (the stock skull and its countdown: bright blobs of six at A; 'none' after the cancel)
                if ($name -eq 'c2selfd' -or $name -eq 'c2selfd2') { $out += ("selfd {0} icon {1}" -f $name, (C2-LabelsAmong (C2-Blobs 'bright' 6) @('A', 'B'))) }
                if ($name -eq 'c2plate') {
                    # 1 Oct 2026 (review row 61): the ring's size beside its place - the power-of-two bucket of the largest plate blob
                    # within 60 px of A (healthy 930-935 px -> 512; another unit's plate permuted onto A by a fault of the plate's own
                    # point-draw path, lua-points-vertex-attribute-one-element-ahead: 2999 px -> 2048, runs-v3/20261001-132736-check)
                    $pb = C2-Blobs 'plate' $PlateBlob; $pb = @($pb)
                    $big = 0
                    if ($anch.ContainsKey('A')) {
                        foreach ($bl in $pb) { if ($null -eq $bl) { continue }; $d = [Math]::Sqrt(($bl.cx - $anch['A'][0]) * ($bl.cx - $anch['A'][0]) + ($bl.cy - $anch['A'][1]) * ($bl.cy - $anch['A'][1])); if ($d -lt 60.0 -and $bl.cnt -gt $big) { $big = $bl.cnt } }
                    }
                    $bucket = $(if ($big -gt 0) { [int][math]::Pow(2, [math]::Floor([math]::Log($big, 2))) } else { 0 })
                    $out += ("plate {0} at {1} size {2}" -f $name, (C2-Labels $pb), $bucket)
                }
                if ($name -eq 'c2icons') {
                    # (sixth form: the default icon is a DOTTED ring of ~10 px whose dots are not 4-connected - MEASURED on
                    # solo 20260925-225245, fragments of three pixels - and the engine draws a radar-only unit's icon at its
                    # radar error position, which wanders; so: the bright pixels within 40 px of A, grown by one pixel,
                    # their 4-connected components, the largest one's box over its own bright pixels, rounded up to fours)
                    $ax = $anch['A'][0]; $ay = $anch['A'][1]
                    $near = New-Object 'System.Collections.Generic.HashSet[int]'
                    foreach ($k in $c2cores['bright']) { $ky = [int][Math]::Floor($k / 4096); $kx = $k - $ky * 4096; if ((($kx - $ax) * ($kx - $ax) + ($ky - $ay) * ($ky - $ay)) -le 1600) { [void]$near.Add($k) } }
                    $grown = New-Object 'System.Collections.Generic.HashSet[int]'
                    foreach ($k in $near) { foreach ($dy in @(-1, 0, 1)) { foreach ($dx in @(-1, 0, 1)) { [void]$grown.Add($k + $dy * 4096 + $dx) } } }
                    $seen = New-Object 'System.Collections.Generic.HashSet[int]'; $bestN = 0; $bestBox = $null
                    foreach ($start in $grown) {
                        if ($seen.Contains($start)) { continue }
                        $stack = New-Object 'System.Collections.Generic.Stack[int]'; $stack.Push($start); [void]$seen.Add($start)
                        $n = 0; $bx0 = 99999; $by0 = 99999; $bx1 = -1; $by1 = -1
                        while ($stack.Count -gt 0) {
                            $cur = $stack.Pop()
                            if ($near.Contains($cur)) { $n++; $cy = [int][Math]::Floor($cur / 4096); $cxx = $cur - $cy * 4096; if ($cxx -lt $bx0) { $bx0 = $cxx }; if ($cxx -gt $bx1) { $bx1 = $cxx }; if ($cy -lt $by0) { $by0 = $cy }; if ($cy -gt $by1) { $by1 = $cy } }
                            foreach ($nb in @(($cur + 1), ($cur - 1), ($cur + 4096), ($cur - 4096))) { if ($grown.Contains($nb) -and -not $seen.Contains($nb)) { [void]$seen.Add($nb); $stack.Push($nb) } }
                        }
                        if ($n -gt $bestN) { $bestN = $n; $bestBox = @(($bx1 - $bx0 + 1), ($by1 - $by0 + 1)) }
                    }
                    if ($bestN -ge 6) { $out += ("icon {0} A {1}x{2}" -f $name, ([int][Math]::Ceiling($bestBox[0] / 4.0) * 4), ([int][Math]::Ceiling($bestBox[1] / 4.0) * 4)) } else { $out += ("icon {0} A none" -f $name) }
                }
            } else { $out += ("c2-UNAVAILABLE {0}: no anchors in the marker" -f $name) }
        }
        if ($name -eq '9q') {
            # The two team-1 units in the central 300x300: red pixels (saturation >= 0.6, value >= 0.4, hue
            # within 14 degrees of the marker's team-1 colour), split at the median row into the north cluster (the
            # test unit, z 8600) and the south cluster (the reference, z 8700). Each cluster's centroid x is then
            # classified as the NEAREST of the game's own screen anchors (marker 'anchors='): A, M (midpoint of
            # A-B), B for the north cluster; C, N, D for the south. MEASURED 16 Sep 2026: raw centroids move by one
            # pixel between runs while the anchors lie 55 pixels apart (a 0.95 cut left under ten shaded pixels per unit
            # and was dropped); the stale-snapshot build moves the test
            # unit from B to M (a 54-pixel shift on this camera). Healthy: north at B, south at N.
            $t1 = $teams | Where-Object { $_.id -eq 1 } | Select-Object -First 1
            $anch = @{}
            if ($f.ContainsKey('anchors')) { foreach ($an in ($f['anchors'] -split ';')) { if ($an -match '^([A-Z]):(-?\d+),(-?\d+)$') { $anch[$Matches[1]] = @([int]$Matches[2], [int]$Matches[3]) } } }
            if ($null -ne $t1 -and $anch.Count -eq 6) {
                $cx0 = [int]($img.w / 2) - 150; $cy0 = [int]($img.h / 2) - 150
                # (5 Oct 2026, the 9r rule above: the red pixels kept are those of the 4-connected red pieces that hold a core
                # pixel - MEASURED over the 442 kept 9q captures, the one record it moves is mm3-lua-uniform-first-value-kept's of
                # the 18 Sep 2026 sweep, 'view test M' -> 'B', the healthy value)
                $q9 = New-Object 'System.Collections.Generic.HashSet[int]'; $q9core = New-Object 'System.Collections.Generic.HashSet[int]'
                for ($yy = $cy0; $yy -lt $cy0 + 300; $yy++) {
                    for ($xx = $cx0; $xx -lt $cx0 + 300; $xx++) {
                        $o = $yy * $stride + $xx * 4
                        $hsv = Get-Hsv ([int]$px[$o + 2]) ([int]$px[$o + 1]) ([int]$px[$o])
                        $hd = Hue-Dist $hsv[0] $t1.h
                        if ($hsv[1] -ge 0.6 -and $hsv[2] -ge 0.4 -and $hd -le 14.0) {
                            [void]$q9.Add($yy * 4096 + $xx)
                            if ($hd -le $RedCoreH) { [void]$q9core.Add($yy * 4096 + $xx) }
                        }
                    }
                }
                $pts = @(); $seen = New-Object 'System.Collections.Generic.HashSet[int]'
                foreach ($start in $q9) {
                    if ($seen.Contains($start)) { continue }
                    $stack = New-Object 'System.Collections.Generic.Stack[int]'; $stack.Push($start); [void]$seen.Add($start)
                    $piece = New-Object 'System.Collections.Generic.List[int]'; $hasCore = $false
                    while ($stack.Count -gt 0) {
                        $cur = $stack.Pop(); $piece.Add($cur)
                        if ($q9core.Contains($cur)) { $hasCore = $true }
                        foreach ($nb in @(($cur + 1), ($cur - 1), ($cur + 4096), ($cur - 4096))) { if ($q9.Contains($nb) -and -not $seen.Contains($nb)) { [void]$seen.Add($nb); $stack.Push($nb) } }
                    }
                    if ($hasCore) { foreach ($k in $piece) { $ky = [int][Math]::Floor($k / 4096); $pts += ,@(($k - $ky * 4096), $ky) } }
                }
                if ($pts.Count -lt 6) { $out += ("view clusters 0") }
                else {
                    $ys = @($pts | ForEach-Object { $_[1] } | Sort-Object); $med = $ys[[int]($ys.Count / 2)]
                    $north = @($pts | Where-Object { $_[1] -lt $med }); $south = @($pts | Where-Object { $_[1] -ge $med })
                    $out += ("view clusters {0}" -f $(if ($north.Count -gt 0 -and $south.Count -gt 0) { 2 } else { 1 }))
                    function Nearest-X($set, [string[]]$labels) {
                        $sx = 0; foreach ($q in $set) { $sx += $q[0] }; $cxm = $sx / [double]$set.Count
                        $bestL = ''; $bestD = 1e9
                        foreach ($lb in $labels) { $d = [Math]::Abs($cxm - $anch[$lb][0]); if ($d -lt $bestD) { $bestD = $d; $bestL = $lb } }
                        return $bestL
                    }
                    if ($north.Count -gt 0) { $out += ("view test {0}" -f (Nearest-X $north @('A','M','B'))) }
                    if ($south.Count -gt 0) { $out += ("view ref {0}" -f (Nearest-X $south @('C','N','D'))) }
                }
            } else { $out += 'view-UNAVAILABLE no team-1 colour or anchors in the marker' }
        }
        return $out
    }
    $script:capHwnd = @{}; $script:capSeen = @{}; $script:capMarks = @{}
    $script:k18s = @{}   # B4 / K18: leg -> its display sampler (Start-K18Sampler), started in Scan-Captures
    $script:k18win = [hashtable]::Synchronized(@{})   # B4 / K18: leg -> window handle, the gui and gui2 windows as they come up
    # Fail-safes (operator, 17 Sep 2026): a paused hold is captured and measured more than once. The name records take
    # 'found' from any attempt (an OCR read that misses is read again from a fresh capture of the same held frame);
    # every other record must agree between two captures of the frame, and a third capture decides when the first
    # two differ. A residual disagreement is written out as a loud line, never chosen silently. The pregame marker
    # is not a paused hold (the countdown runs on), so its retries read its one image again instead of capturing
    # anew. Every attempt's image is kept beside the canonical one ('<tag>-cap-<name>-a<k>.png').
    function Capture-And-Measure([IntPtr]$h, [string]$png, [string]$name, [string]$fields, [bool]$recapture) {
        $attempts = @(); $cursorIn = $false
        $maxTries = $(if ($recapture) { 3 } else { 1 })   # one image can only be read one way
        for ($try = 1; $try -le $maxTries; $try++) {
            $p = $png -replace '\.png$', ("-a{0}.png" -f $try)
            if ($try -eq 1 -or $recapture) {
                if ($try -gt 1) { Start-Sleep -Milliseconds 300 }
                # 30 Sep 2026: the physical cursor moved out before every capture, not only at the window's appearance - the
                # engine draws its own cursor sprite at the physical position, and a cursor over gui3's grid-menu cell read the
                # cell's text away (runs-v3/20260930-142814-check: 'menuocr (no text)' at plq5, the cursor inside at every gui3
                # capture). The engine draws no cursor once the OS cursor left the window (MouseHandler.cpp WindowLeave).
                if (-not (Capture-Window $h $p)) { return @{ ok = $false; lines = @(); attempts = $try } }
            } else {
                Copy-Item -LiteralPath ($png -replace '\.png$', '-a1.png') -Destination $p -Force
            }
            $lines = @(Measure-Capture $p $name $fields)
            $attempts += ,@{ png = $p; lines = $lines }
            $namesMissing = @($lines | Where-Object { $_ -match '^name \S+ missing$' }).Count
            $agree = $false
            if ($try -ge 2) {
                $other = @($lines | Where-Object { $_ -notmatch '^name ' }) -join "`n"
                $prevOther = @($attempts[$try - 2].lines | Where-Object { $_ -notmatch '^name ' }) -join "`n"
                $agree = ($other -eq $prevOther)
            } elseif (-not $recapture) { $agree = $true }   # the pregame image: one read, re-read only for a missing name
            if ($agree -and $namesMissing -eq 0) { break }
        }
        $n = $attempts.Count
        $finalIdx = $n - 1
        $loud = @()
        # (26 Sep 2026: a log line, not a record - a STATIONARY physical cursor inside the window is harmless and lay inside in
        # every pinned run; only its motion inside moves the engine's position. The run condition stays: keep the mouse off
        # the game windows while a run is on.)
        if ($recapture -and $n -ge 2) {
            $o = @(); foreach ($a in $attempts) { $o += ,(@($a.lines | Where-Object { $_ -notmatch '^name ' }) -join "`n") }
            if ($o[$n - 1] -ne $o[$n - 2]) {
                if ($n -ge 3 -and $o[$n - 1] -eq $o[0]) { }                       # captures 1 and 3 agree: the last stands
                elseif ($n -ge 3 -and $o[$n - 2] -eq $o[0]) { $finalIdx = $n - 2 } # captures 1 and 2 agree
                else { $loud += ("cap-DISAGREE {0} captures of the held frame measured differently" -f $n) }
            }
        }
        $out = @()
        foreach ($l in $attempts[$finalIdx].lines) {
            if ($l -match '^name (\S+) (found|missing)$') {
                $nm = $Matches[1]
                $anyFound = @($attempts | Where-Object { $_.lines -contains ("name {0} found" -f $nm) }).Count -gt 0
                $out += ("name {0} {1}" -f $nm, $(if ($anyFound) { 'found' } else { 'missing' }))
            } else { $out += $l }
        }
        $out += $loud
        # the canonical image is the record's source. Copied as BYTES and verified (PNG signature): Copy-Item of a file
        # just written produced full-size ZERO-FILLED copies here (18 Sep 2026, 8 of 42 kept images), as it had for the
        # savegame leg on 8 Sep 2026.
        $bytes = [IO.File]::ReadAllBytes($attempts[$finalIdx].png)
        if ($bytes.Length -lt 8 -or $bytes[0] -ne 0x89 -or $bytes[1] -ne 0x50 -or $bytes[2] -ne 0x4E -or $bytes[3] -ne 0x47) { $loud += 'cap-IMAGE the attempt image is not a PNG' }
        [IO.File]::WriteAllBytes($png, $bytes)
        return @{ ok = $true; lines = $out; attempts = $n; loud = $loud.Count }
    }
    function Scan-Captures {
        # B4 / K18 (25 Sep 2026): gui2's window goes to the display sampler as it comes up. (The gui window was sampled too
        # for one pin: MEASURED, its reads mostly carried no strip - 334 counted of a full check, 70 torn - it read two
        # backward steps on the base engine, and every read of it cost gui2 a sample: 2421 + 334 against the floor of
        # 2996. PrintWindow under a full check's load: 53 ms a call, ~19 a second, ~4700 over gui2's ~250 s alone.)
        # 26 Sep 2026: gui4's window too - gui2 alone runs ~138 s since gui3 starts after gui (2900 / 2967 samples in pin b1a
        # against the floor of 2996); gui4 draws the strips as well (its bottom rows are free: a spectator, default widgets)
        # 30 Sep 2026: gui3's window too (it draws the strip since then), each window its own sampler runspace
        foreach ($kt in @('gui2', 'gui3')) {
            if ($script:k18win.ContainsKey($kt) -or -not $procs.ContainsKey($kt)) { continue }
            $kp = $procs[$kt]
            if ($null -eq $kp -or $kp.HasExited) { continue }
            $kp.Refresh(); $kh = $kp.MainWindowHandle
            if ($kh -ne [IntPtr]::Zero) {
                $script:k18win[$kt] = $kh
                $script:k18s[$kt] = Start-K18Sampler $script:k18win $kt (Join-Path $outDir ('gui2-k18-{0}.txt' -f $kt)) (Join-Path $outDir 'gui2-k18.stop')
                Write-Host ("  [{0}] display sampler: window added" -f $kt)
            }
        }
        foreach ($cl in @($legs | Where-Object { $_.capture })) {
            $ct = $cl.tag
            if (-not $procs.ContainsKey($ct)) { continue }
            $cp = $procs[$ct]
            if ($null -eq $cp -or $cp.HasExited) { continue }
            if (-not $script:capHwnd.ContainsKey($ct) -or $script:capHwnd[$ct] -eq [IntPtr]::Zero) {
                $cp.Refresh(); $script:capHwnd[$ct] = $cp.MainWindowHandle
                if ($script:capHwnd[$ct] -ne [IntPtr]::Zero) { Isolate-GameWindow $script:capHwnd[$ct] $ct }
            }
            $conP = Join-Path $outDir "$ct-console.txt"
            if (-not (Test-Path -LiteralPath $conP)) { continue }
            $ctxt = Get-Content -LiteralPath $conP -Raw -ErrorAction SilentlyContinue
            if (-not $ctxt) { continue }
            $cms = [regex]::Matches($ctxt, '(?m)chkcap:(\S+)([^\r\n]*)')
            if (-not $script:capSeen.ContainsKey($ct)) { $script:capSeen[$ct] = 0 }
            for ($k = $script:capSeen[$ct]; $k -lt $cms.Count; $k++) {
                $name = $cms[$k].Groups[1].Value; $fields = $cms[$k].Groups[2].Value.Trim()
                $png = Join-Path $outDir ("{0}-cap-{1}.png" -f $ct, $name)
                $res = Capture-And-Measure $script:capHwnd[$ct] $png $name $fields ($name -ne 'pregame')
                if (-not $script:capMarks.ContainsKey($ct)) { $script:capMarks[$ct] = @() }
                $script:capMarks[$ct] += @{ name = $name; fields = $fields; ok = $res.ok; lines = $res.lines }
                Write-Host ("  [{0}] capture '{1}' {2} ({3} attempt(s){4})" -f $ct, $name, $(if ($res.ok) { 'taken' } else { 'FAILED' }), $res.attempts, $(if ($res.loud) { ', ' + $res.loud + ' loud line(s)' } else { '' }))
                # the hold's release (operator, 17 Sep 2026): the gadget keeps the game paused until this file exists in
                # the leg's write dir, so the captures and their reads always see the held frame
                Set-Content -LiteralPath (Join-Path (Join-Path $legRoot $ct) ("chk_ack_{0}.txt" -f $name)) -Value ("ok attempts={0}" -f $res.attempts) -NoNewline
                $script:capSeen[$ct] = $k + 1
            }
        }
    }
    $guiHwnd = [IntPtr]::Zero
    $guiLeg = $legs | Where-Object { $_.tag -eq 'gui' }
    $withGui = @($legs | Where-Object { $_.tag -eq 'h1' })
    $rest   = @($legs | Where-Object { $_.tag -ne 'gui' -and $_.tag -ne 'h1' -and -not $_.after })
    if ($HeadlessDelaySeconds -ge 0) {
        # Explicit schedule override: gui launches alone and EVERY headless leg is on
        # the same trigger (immediately for 0, the fixed delay otherwise).
        $withGui = @()
        $rest    = @($legs | Where-Object { $_.tag -ne 'gui' -and -not $_.after })
    }

    # R1-031 / R1-023 / R1-009 (7 Sep 2026): dependent legs ('after') start on their own condition,
    # polled from WHICHEVER leg the wait loop below is on AND from the gui load-phase wait (measured 7 Sep
    # 2026: polled only from the wait loop, c1 started 15 s after its host and the host's game waited
    # for it), so a dependent of a later leg is not held until the earlier legs exit. A 'saveName' leg starts when the parent's save file has kept its
    # size over four polls (one second) - the parent still has its last 300 frames and the second game
    # to run, and waiting for its exit cost ~25 s of wall time; a 'startOn' leg starts when the
    # parent's console holds that line (the client pair's host is listening before it); any other
    # dependent starts when its parent has exited (the rejoining client after the first one's quit).
    $script:saveSizeSeen = @{}
    $script:exitSeen = @{}
    $script:released = @{}
    # R1-009 (7 Sep 2026): a leg with 'releases' lets its host quit once it has exited (or never started):
    # the marker file the host's oracle polls past END (chk3_oracle.lua PAIR_HOST, VFS.FileExists 'chk3-quit.txt').
    function Release-FinishedHosts {
        foreach ($dep in @($legs | Where-Object { $_.releases })) {
            if ($script:released.ContainsKey($dep.tag)) { continue }
            if (-not $procs.ContainsKey($dep.tag)) { continue }
            $pr = $procs[$dep.tag]
            if ($null -ne $pr -and -not $pr.HasExited) { continue }
            $marker = Join-Path $legRoot ("{0}\chk3-quit.txt" -f $dep.releases)
            Set-Content -LiteralPath $marker -Value ("released by {0} at {1:HH:mm:ss.fff}" -f $dep.tag, (Get-Date)) -NoNewline
            $script:released[$dep.tag] = $true
            Write-Host ("  [{0}] released: {1} has {2} - quit marker written" -f $dep.releases, $dep.tag, $(if ($null -eq $pr) { 'never started' } else { 'exited' }))
        }
    }
    # The 60% leg (30 Sep 2026): a leg with 'goAfterAll' gets 'chk3-go.txt' in its write dir - the marker its unsynced oracle
    # polls while paused at frame 1 (chk3_oracle.lua paceUpdate) - once every OTHER leg has exited or never started (the
    # default again since 9 Nov 2026, see $PaceAlongside), or with -PaceAlongside as soon as it runs (the 3 Oct 2026 order).
    function Release-PaceLeg {
        foreach ($dep in @($legs | Where-Object { $_.goAfterAll })) {
            if ($script:released.ContainsKey('go:' + $dep.tag)) { continue }
            if ($PaceAlongside) {
                # (ruling 44) alongside, the default from 3 Oct to 9 Nov 2026: the marker as soon as the pace leg itself is running
                if (-not $procs.ContainsKey($dep.tag) -or $null -eq $procs[$dep.tag]) { continue }
            } else {
                $others = @($legs | Where-Object { $_.tag -ne $dep.tag })
                $pending = @($others | Where-Object { -not $procs.ContainsKey($_.tag) -or ($null -ne $procs[$_.tag] -and -not $procs[$_.tag].HasExited) })
                if ($pending.Count -gt 0) { continue }
            }
            $marker = Join-Path $legRoot ('{0}\chk3-go.txt' -f $dep.tag)
            Set-Content -LiteralPath $marker -Value ($(if ($PaceAlongside) { 'alongside: released at {0:HH:mm:ss.fff}' } else { 'every other leg exited at {0:HH:mm:ss.fff}' }) -f (Get-Date)) -NoNewline
            $script:released['go:' + $dep.tag] = $true
            Write-Host ('  [{0}] released: {1} - go marker written' -f $dep.tag, $(if ($PaceAlongside) { 'alongside the other legs' } else { 'every other leg has exited' }))
        }
    }
    # 1 Oct 2026 ($CloseCrashBox, see the flag): a running leg's modal crash box found (ChkCrashBox.Find: the dialog windows of
    # its process), its caption and text appended to <tag>-crashbox.txt, and closed - the engine then takes its own crash
    # exit. Once a second. A box still up a second after the close is reported once and left to the deadline; a dialog whose
    # caption is not the engine's is reported and left alone.
    function Close-CrashBoxes {
        if (-not $CloseCrashBox) { return }
        if ($script:crashBoxSw.ElapsedMilliseconds -lt 1000) { return }
        $script:crashBoxSw.Restart()
        foreach ($t in @($procs.Keys)) {
            $pr = $procs[$t]
            if ($null -eq $pr) { continue }
            $alive = $false; try { $alive = -not $pr.HasExited } catch {}
            if (-not $alive) { continue }
            $hits = [ChkCrashBox]::Find($pr.Id); $hits = @($hits)
            foreach ($h in $hits) {
                $hwnd, $caption, $text = $h -split '\|', 3
                $key = "$t|$hwnd"
                if ($script:crashBoxes.ContainsKey($key)) {
                    if ($script:crashBoxes[$key] -eq 'closed') { Write-Host ("  [{0}] crash box still up a second after the close - left to the deadline" -f $t); $script:crashBoxes[$key] = 'stuck' }
                    continue
                }
                $secs = [math]::Round($sw.Elapsed.TotalSeconds, 1)
                Add-Content -LiteralPath (Join-Path $outDir ($t + '-crashbox.txt')) -Value ("{0:HH:mm:ss.fff} pid {1} after {2} s caption '{3}' text '{4}'" -f (Get-Date), $pr.Id, $secs, $caption, $text)
                if ($caption -match '^(Spring|Recoil)') {
                    $ok = [ChkCrashBox]::Close([long]$hwnd)
                    $script:crashBoxes[$key] = 'closed'
                    Write-Host ("  [{0}] crash box '{1}' after {2} s - closed (WM_CLOSE posted: {3}); the engine exits through its own crash path" -f $t, $caption, $secs, $ok)
                } else {
                    $script:crashBoxes[$key] = 'foreign'
                    Write-Host ("  [{0}] dialog '{1}' seen after {2} s (not the engine's crash box) - left alone" -f $t, $caption, $secs)
                }
            }
        }
    }
    function Start-DueDependents {
        foreach ($dep in @($legs | Where-Object { $_.after })) {
            if ($procs.ContainsKey($dep.tag)) { continue }
            if (-not $procs.ContainsKey($dep.after)) { continue }
            $parent = $procs[$dep.after]
            if ($null -eq $parent) { Write-Host ("  [{0}] NOT started: parent {1} never started" -f $dep.tag, $dep.after); $procs[$dep.tag] = $null; continue }
            $due = $false; $how = ''
            if ($dep.saveName) {
                $sf = Join-Path $legRoot ("{0}\Saves\{1}" -f $dep.after, $dep.saveName)
                if (Test-Path -LiteralPath $sf) {
                    $sz = (Get-Item -LiteralPath $sf).Length
                    if ($sz -gt 0) {
                        $key = $dep.tag
                        if (-not $script:saveSizeSeen.ContainsKey($key) -or $script:saveSizeSeen[$key].size -ne $sz) { $script:saveSizeSeen[$key] = @{ size = $sz; n = 1 } }
                        else { $script:saveSizeSeen[$key].n++ }
                        if ($script:saveSizeSeen[$key].n -ge 4 -and (Test-SaveComplete $sf)) { $due = $true; $how = ("from {0}'s save ({1} bytes, complete, parent still running)" -f $dep.after, $sz) }
                    }
                }
                # the parent's exit is the simplest proof the file is complete
                if (-not $due -and $parent.HasExited -and (Test-Path -LiteralPath $sf) -and (Test-SaveComplete $sf)) { $due = $true; $how = ("from {0}'s save" -f $dep.after) }
                # 15 Sep 2026: the parent exited and never wrote the save - nothing can make this leg due, so it
                # is marked never started (the wait loop stops polling for it) instead of waiting to the timeout.
                if (-not $due -and $parent.HasExited -and -not (Test-Path -LiteralPath $sf)) { Write-Host ("  [{0}] NOT started: parent {1} exited without its save" -f $dep.tag, $dep.after); $procs[$dep.tag] = $null; continue }
            } elseif ($dep.startOn) {
                $con = Join-Path $outDir ("{0}-console.txt" -f $dep.after)
                $ctxt = if (Test-Path -LiteralPath $con) { Get-Content -LiteralPath $con -Raw -ErrorAction SilentlyContinue } else { $null }
                if ($ctxt -and $ctxt.Contains($dep.startOn)) { $due = $true; $how = ("on {0}'s console line '{1}'" -f $dep.after, $dep.startOn) }
                elseif ($parent.HasExited) { Write-Host ("  [{0}] NOT started: parent {1} exited without '{2}'" -f $dep.tag, $dep.after, $dep.startOn); $procs[$dep.tag] = $null; continue }
            } elseif ($parent.HasExited) {
                # R1-009 (7 Sep 2026): the server closes a quitting player's link one second after its
                # NETMSG_QUIT (GameParticipant::Kill flush delay, rts/Net/GameParticipant.cpp:52 / :72); a
                # rejoin inside that window is bound as a link RECONNECTION and gets no game data (measured:
                # 'Connection reestablished' 1.15 s after the quit, and the client timed out waiting for it).
                # The delay counts from the moment THIS loop first saw the parent gone (measured 7 Sep 2026:
                # counted from Process.ExitTime the rejoin started 0.1 s after the exit).
                # 4 Oct 2026: counted by Stopwatch, not the local clock (it jumped an hour at 02:00 that day, daylight saving)
                if (-not $script:exitSeen.ContainsKey($dep.after)) { $script:exitSeen[$dep.after] = [Diagnostics.Stopwatch]::StartNew() }
                $delay = if ($dep.startDelaySeconds) { [double]$dep.startDelaySeconds } else { 0.0 }
                $since = $script:exitSeen[$dep.after].Elapsed.TotalSeconds
                if ($since -ge $delay) { $due = $true; $how = ("{0:F1} s after {1}'s exit was seen (delay {2} s; process exit time {3:HH:mm:ss.fff}, now {4:HH:mm:ss.fff})" -f $since, $dep.after, $delay, $parent.ExitTime, (Get-Date)) }
            }
            if (-not $due) { continue }
            try { $procs[$dep.tag] = Start-Leg $dep; Write-Host ("  [{0}] started {1}" -f $dep.tag, $how) }
            catch { Write-Host ("  [{0}] NOT started: {1}" -f $dep.tag, $_.Exception.Message); $procs[$dep.tag] = $null }
        }
    }
    if ($guiLeg -and -not $Sequential) {
        $procs['gui'] = Start-Leg $guiLeg
        foreach ($leg in $withGui) { $procs[$leg.tag] = Start-Leg $leg }
        if ($HeadlessDelaySeconds -eq 0) {
            foreach ($leg in $rest) { $procs[$leg.tag] = Start-Leg $leg }
            $rest = @()
        }
        # P3-13. THE GUI LEG NEVER RECOVERS IF ITS WINDOW IS HIDDEN DURING LOAD.
        # Measured, and the split is clean:
        #   hidden while loading (f=-1) : 8 of 8 runs never finished (1 organic, 7 forced)
        #   hidden after load    (f=924): 1 of 1 finished
        # The defect is upstream and not ours. FBO::IsReady() IS globalRendering->active
        # (FBO.cpp:38); SDL_WINDOWEVENT_HIDDEN clears it (SpringApp.cpp:1156, the only
        # write in the engine besides _SHOWN); the forced 30-second redraw then reaches
        # CGlobalRendering::CalcGLDeltaTime, whose
        #     while (!res) { glGetQueryObjectiv(.., GL_QUERY_RESULT_AVAILABLE, &res); }
        # (GlobalRendering.cpp:745) has NO timeout and never returns, because with the
        # window gone no frame was ever submitted for that query. It is on the draw path
        # at all only because the oracle enables the profiler ('debug 1' at f=100) - the
        # sole caller is ProfileDrawer.cpp:502. See P3-17.
        # FOCUS LOSS IS NOT THIS. SDL_WINDOWEVENT_FOCUS_LOST is handled separately
        # (SpringApp.cpp:1175) and does not touch active, so an unfocused borderless
        # window keeps rendering - which is the whole point of borderless.
        # THIS DOES NOT HIDE THE EVENT: the HIDDEN line stays in the console, status.py
        # still counts it, and every restore is printed. What it removes is a 10-minute
        # timeout that yields NO VERDICT because something covered a window for a moment.
        # Load phase only, as scoped: no post-load hide has ever failed to finish, and
        # re-showing a window all run would fight an operator who hid it on purpose.
        if (-not ('Chk.Win' -as [type])) {
            # No version guard, unlike ChkDigest: this is one P/Invoke to a fixed OS API
            # with none of our logic in it, so a stale copy cannot compute a wrong answer.
            Add-Type -Namespace Chk -Name Win -MemberDefinition @'
[DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
'@
        }
        # THE HANDLE MUST BE CAPTURED BEFORE THE HIDE, and the first version of this did
        # not: Process.MainWindowHandle enumerates only VISIBLE top-level windows, so the
        # instant the window is hidden it returns IntPtr.Zero. The restore therefore had
        # nothing to act on at exactly the moment it was needed, silently did nothing, and
        # five trials hung as before. Remember the handle while the window is still up.
        $guiCon = Join-Path $outDir 'gui-console.txt'
        $waited = 0
        $restored = 0
        $guiHwnd = [IntPtr]::Zero
        while ($waited -lt 120) {
            Start-Sleep -Milliseconds 500; $waited += 0.5
            Scan-Captures         # gui2's pregame marker can land while gui is still loading
            Start-DueDependents   # client pair: c1 joins while its host is still loading, not after this wait
            Close-CrashBoxes      # a box at load (a content error) would otherwise hold this leg to the deadline
            if ($procs['gui'].HasExited) { break }
            if ($guiHwnd -eq [IntPtr]::Zero) {
                $procs['gui'].Refresh()
                $guiHwnd = $procs['gui'].MainWindowHandle
                if ($guiHwnd -ne [IntPtr]::Zero) { Isolate-GameWindow $guiHwnd 'gui' }
            }
            if (-not (Test-Path $guiCon)) { continue }
            $txt = Get-Content -LiteralPath $guiCon -Raw -ErrorAction SilentlyContinue
            if (-not $txt) { continue }
            $hid = ([regex]::Matches($txt, 'SDL_WINDOWEVENT_HIDDEN\]\[1\]')).Count
            if ($hid -gt $restored) {
                if ($guiHwnd -ne [IntPtr]::Zero) {
                    # SW_SHOWNA (8), not SW_SHOW: re-show WITHOUT activating, so this
                    # cannot steal focus from whatever the operator is doing.
                    [void][Chk.Win]::ShowWindow($guiHwnd, 8)
                    $restored = $hid
                    Write-Host ("  [gui] WINDOW HIDDEN DURING LOAD (occurrence {0}) - restored" -f $hid)
                } else {
                    # Never fail silently here. If this fires, the leg is going to hang
                    # and the operator should see WHY rather than a bare 10-minute timeout.
                    Write-Host ("  [gui] WINDOW HIDDEN DURING LOAD (occurrence {0}) and no " +
                                "handle was captured - CANNOT RESTORE, expect a hang (P3-13)." -f $hid)
                    $restored = $hid
                }
            }
            if ($HeadlessDelaySeconds -gt 0 -and $rest.Count -gt 0 -and $waited -ge $HeadlessDelaySeconds) {
                # Fixed head start elapsed; the loop keeps running as the restore watch
                # until the load line, so P3-13 protection is not shortened by this mode.
                Write-Host ("  [gui] fixed {0}s head start elapsed - starting headless legs" -f $HeadlessDelaySeconds)
                foreach ($leg in $rest) { $procs[$leg.tag] = Start-Leg $leg }
                $rest = @()
            }
            if ($txt -match 'Game::Load\]\[8\]') { break }
        }
        Write-Host ("  [gui] load phase done after {0}s{1}" -f $waited,
                    $(if ($rest.Count -gt 0) { ' - starting headless legs' } else { '' }))
        if ($restored) {
            Write-Host ("  [gui] NOTE: the window was hidden {0}x during load and restored." -f $restored)
            Write-Host  '        Without that the leg would have hung until the timeout (P3-13).'
        }
        foreach ($leg in $rest) { $procs[$leg.tag] = Start-Leg $leg }
    } else {
        foreach ($leg in $legs) {
            if ($leg.after) { continue }   # R1-031: started when its parent exits (wait loop below)
            $procs[$leg.tag] = Start-Leg $leg
            if ($Sequential) { $procs[$leg.tag].WaitForExit() }
        }
    }

    # 4 Oct 2026: the legs' deadline by Stopwatch, not the local clock - the clock jumped an hour at 02:00 that day
    # (daylight saving, AUS Eastern) and a local-clock deadline fires early or late by the jump
    $legsSw = [Diagnostics.Stopwatch]::StartNew(); $deadlineS = 60.0 * $TimeoutMinutes
    # R1-072 (7 Sep 2026): the UI oracle minimises the gui window at f=1500 and prints
    # 'chkora:minimize' first (chk3_oracle_ui.lua widget:GameFrame). Each time that marker
    # appears in the gui console the window is shown again with SW_SHOWNOACTIVATE (4):
    # restored from the minimised state WITHOUT activating, so no focus is taken from the
    # operator. The restore is wall-clock timed on purpose - the records must not depend on
    # when the window comes back - and only the scripted marker triggers it, so a window
    # the operator minimises stays minimised (the P3-13 concern above).
    $minimizeSeen = 0
    $guiConRun = if ($guiHwnd -ne [IntPtr]::Zero) { Join-Path $outDir 'gui-console.txt' } else { $null }
    foreach ($leg in $legs) {
        # a dependent this loop reaches before its condition fired: wait for it here
        while ($leg.after -and -not $procs.ContainsKey($leg.tag)) {
            if ($legsSw.Elapsed.TotalSeconds -gt $deadlineS) { break }
            Start-Sleep -Milliseconds 250
            Scan-Captures
            Start-DueDependents
            Release-FinishedHosts
            Release-PaceLeg
            Close-CrashBoxes
            Poll-Isolation
        }
        $p = $procs[$leg.tag]
        if ($null -eq $p) { Write-Host "  [$($leg.tag)] never started"; continue }
        while (-not $p.HasExited) {
            # scoped by construction: $p is a process THIS script started
            if ($legsSw.Elapsed.TotalSeconds -gt $deadlineS) { Write-Host "[$($leg.tag)] TIMEOUT - killing"; Stop-Process -Id $p.Id -Force }
            Start-Sleep -Milliseconds 250
            Scan-Captures
            Start-DueDependents
            Release-FinishedHosts
            Release-PaceLeg
            Close-CrashBoxes
            Poll-Isolation
            if ($guiConRun -and -not $procs['gui'].HasExited -and (Test-Path -LiteralPath $guiConRun)) {
                $gtxt = Get-Content -LiteralPath $guiConRun -Raw -ErrorAction SilentlyContinue
                if ($gtxt) {
                    $nMin = ([regex]::Matches($gtxt, 'chkora:minimize')).Count
                    if ($nMin -gt $minimizeSeen) {
                        [void][Chk.Win]::ShowWindow($guiHwnd, 4)
                        $minimizeSeen = $nMin
                        Write-Host ("  [gui] scripted minimise seen (occurrence {0}) - window shown again without activation" -f $nMin)
                    }
                }
            }
        }
        Start-DueDependents   # dependents whose condition is this leg's exit
        Release-FinishedHosts
        Release-PaceLeg
    }
    $wall = [math]::Round($sw.Elapsed.TotalSeconds,1)

    # PLAN 8.1 (fault 1): a non-zero exit is a FAIL. Base quitforce exits 0 (PLAN 1.18).
    foreach ($leg in $legs) {
        $t = $leg.tag; $d = Join-Path $legRoot $t
        # Never let an unreadable exit code masquerade as a failure OR a pass: it gets
        # its own status. Silently mapping $null to "non-zero" is what made a quick run
        # of the BASE build report FAIL-EXIT().
        $code = $null
        try { $code = $procs[$t].ExitCode } catch { $code = $null }
        # NO WerFault reaping. v2's wrapper ran `taskkill /F /IM WerFault.exe`, which
        # is UNSCOPED - it kills every Windows error-reporting process on the machine,
        # including ones belonging to unrelated applications. Nothing outside
        # BAR-Checker is ours to touch. The wrapper does not need it: a crashed
        # leg is already detected by its non-zero exit code and its short stream.
        # 1 Oct 2026: the rendered leg's window isolation evidence written (the hit-test and foreground polls of the run)
        if ($script:isolated.ContainsKey($t)) {
            $iso = $script:isolated[$t]
            $iso | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $outDir "$t-input-isolation.json")
            Write-Host ("  [{0}] input isolation: styles {1}; hit-test answered the game window {2} of {3} polls; foreground {4} of {3} polls" -f $t, $iso.styles, $iso.hitTestGame, $iso.polls, $iso.foreground)
        }
        $have = $true
        foreach ($rf in $resultFiles) {
            $src = Join-Path $d $rf
            if (Test-Path $src) { Move-Item $src (Join-Path $outDir "$t-$rf") -Force } else { $have = $false }
        }
        # The 60% leg (30 Sep 2026): h8's raw timers kept ('.tsv', never digested), the reduction digested
        if ($t -eq 'h8') {
            $paceRaw = Join-Path $d 'chk_pace.txt'
            if (Test-Path -LiteralPath $paceRaw) { Move-Item -LiteralPath $paceRaw (Join-Path $outDir "$t-paceraw.tsv") -Force }
            Write-PaceStream (Join-Path $outDir "$t-paceraw.tsv") (Join-Path $outDir "$t-pace.txt")
        }
        # Timing checks (30 Sep 2026): gui2's and gui3's raw draws kept ('.tsv', never digested), the reductions digested
        if ($t -eq 'gui2' -or $t -eq 'gui3') {
            $drawsRaw = Join-Path $d 'chk_draws.txt'
            if (Test-Path -LiteralPath $drawsRaw) { Move-Item -LiteralPath $drawsRaw (Join-Path $outDir "$t-drawsraw.tsv") -Force }
            Write-DrawsStream (Join-Path $outDir "$t-drawsraw.tsv") (Join-Path $outDir "$t-draws.txt") $t
        }
        # C1 (30 Sep 2026): the host legs' paused END read - raw kept ('.tsv', never digested), the reduction digested
        if ($uhmEndLegs -contains $t) {
            $uhmRaw = Join-Path $d 'chk_uhmend.txt'
            if (Test-Path -LiteralPath $uhmRaw) { Move-Item -LiteralPath $uhmRaw (Join-Path $outDir "$t-uhmendraw.tsv") -Force }
            Write-UhmEndStream (Join-Path $outDir "$t-uhmendraw.tsv") (Join-Path $outDir "$t-uhmend.txt")
        }
        # K17 (30 Sep 2026): gui2's raw reads kept beside the run ('.tsv', never digested), the reduced stream digested
        if ($t -eq 'gui2') {
            $k17raw = Join-Path $d 'chk_k17.txt'
            if (Test-Path -LiteralPath $k17raw) { Move-Item -LiteralPath $k17raw (Join-Path $outDir "$t-k17raw.tsv") -Force }
            Write-K17Stream (Join-Path $outDir "$t-k17raw.tsv") (Join-Path $outDir "$t-k17.txt")
        }
        # DumpState writes ClientGameState-<rand>-[a-b].txt; the name carries an
        # unsynced RNG value (DumpState.cpp:275), so glob rather than name it.
        # -LiteralPath is NOT optional here. DumpState names its files
        # ServerGameState-<rand>-[780-783].txt, and PowerShell treats the [..] as a
        # wildcard character class, so Move-Item -Path matched nothing and moved
        # nothing - while this loop still counted 3 and the wrapper printed
        # "dumps=3". That is a vacuous green in the wrapper itself, the same species
        # as Initial-build-faults.md #2, and it was caught by coverage-evidence.py
        # reporting 0 DumpState frames against a run that claimed 3 dumps per leg.
        $dumps = @(Get-ChildItem -LiteralPath $d -Filter '*GameState-*.txt' -ErrorAction SilentlyContinue)
        # Name by FRAME RANGE, never by sort order: the filename embeds
        # guRNG.NextInt(), so 'dump00' meant the [780-783] window on one leg and
        # [1320-1323] on another, and the block keys could never line up across legs.
        $di = 0
        foreach ($f in $dumps) {
            $m = [regex]::Match($f.Name, '\[(\d+)-(\d+)\]')
            $tagPart = if ($m.Success) { "{0}-{1}" -f $m.Groups[1].Value, $m.Groups[2].Value } else { "x{0:d2}" -f $di }
            $target = Join-Path $outDir "$t-dump$tagPart.txt"
            Move-Item -LiteralPath $f.FullName -Destination $target -Force
            if (-not (Test-Path -LiteralPath $target)) { throw "dump collection failed for $($f.Name)" }
            $di++
        }
        # R1-085 (6 Sep 2026): whole-dump digests into the between-runs-only stream. One
        # '#B RUNSDUMP <a>-<b>' block per dump, holding the SHA-256 of every non-dropped line
        # of that dump ([ChkDigest]::WholeDigest), compared by Compare-Legs between the runs
        # of this binary and skipped against the baseline (Is-RunsOnly). The named-field
        # projection stays the per-leg, order-insensitive comparison; this catches any field
        # it does not carry, at the price of only seeing differences BETWEEN legs.
        $runsLines = @()
        foreach ($df in (Get-ChildItem $outDir -Filter "$t-dump*.txt" | Sort-Object Name)) {
            $range = $df.BaseName -replace "^$t-dump", ''
            $runsLines += "#B RUNSDUMP $range"
            $runsLines += ('whole ' + [ChkDigest]::WholeDigest($df.FullName))
        }
        if ($runsLines.Count -gt 0) {
            Set-Content -LiteralPath (Join-Path $outDir "$t-runsonly.txt") -Value ($runsLines -join "`n") -NoNewline
        }
        # NET view: digest the demo the engine already wrote. No extra run, no extra
        # wall time, and nothing about the game changes - the demo exists either way.
        # It is written as a normal $t-net.txt so the EXISTING block machinery digests
        # and compares it; no new compare path, and therefore no new place to be
        # vacuously green. If the engine wrote no demo the file is absent, and the
        # missing blocks fail the comparison, which is the correct direction to fail in.
        $dem = @(Get-ChildItem -LiteralPath (Join-Path $d 'demos') -Filter '*.sdfz' -ErrorAction SilentlyContinue |
                 Sort-Object LastWriteTime)
        if ($dem.Count -gt 0) {
            # R1-023 (7 Sep 2026): every demo of the leg in write order - the in-process second game
            # records its own demo (SpringApp::Reload resets the recorder), and its blocks get the
            # digest's '##2' names like every other repeated block.
            $projAll = @()
            # 18 Sep 2026: the second demo is the in-process second game (R1-023), which ends at 760 (chk3_oracle.lua
            # END_FRAME); its net record is cut at 660, the same 100-frame margin as every leg (NetFrameBound above). From
            # 7 Sep 2026 it was cut at the leg's 4700, so its tail was decided by the shutdown: keyframes 42/43/46 and sync
            # responses 11/12 across three runs of 18 Sep 2026 (the wall time variance runs).
            $demoIdx = 0
            foreach ($dm in $dem) {
                $bound = if ($demoIdx -ge 1) { 660 } elseif ($leg.netFrameBound) { [int]$leg.netFrameBound } else { 4700 }
                $pr = [ChkDigest]::NetProjection($dm.FullName, [bool]$leg.multi, $bound, [bool]($leg.client -or $leg.ownLuaMsgsOut)); if ($pr) { $projAll += $pr }
                $demoIdx++
            }
            if ($projAll.Count -gt 0) { Set-Content -LiteralPath (Join-Path $outDir "$t-net.txt") -Value ($projAll -join "`n") -NoNewline }
        }
        # N3-002 (6 Sep 2026): ON-DISK FOOTPRINT, one per-leg block '#B FOOTPRINTPERLEG 0'.
        #   cfg <line>    every line of the config file the leg was launched with, AFTER the
        #                 run - the engine rewrites it (BAR's settings), and measured stable per
        #                 leg over five base runs except two lines dropped by exact prefix:
        #                 'HostPortDefault = ' (written by this wrapper, per slot) and
        #                 'music_loadscreen_track = ' (BAR luaintro/Addons/music.lua:145/153
        #                 picks the loadscreen track with math.random), and one line whose
        #                 VALUE is replaced by N: 'snd_volbattle = ' (gui leg only; see below).
        #   entry <path>  every file and directory under the leg's write directory, relative,
        #                 sorted, digits normalised to N (dump names carry a random number, the
        #                 demo name a timestamp) and demo files collapsed to 'demos/*.sdfz'
        #                 (the name also carries the engine version, P2-1's lesson).
        #   inst <name>   the top-level entries of games\BAR.sdd - constant on the base engine,
        #                 paired with the live lines above so the probe is visibly active.
        # A candidate that writes a new key, a stray file or directory, or touches the installed
        # content moves this block; a legitimate optimization leaves the disk as the base does.
        $fpLines = @('#B FOOTPRINTPERLEG 0')
        $cfgFile = Join-Path $outDir "$t.cfg"
        if (Test-Path -LiteralPath $cfgFile) {
            foreach ($cl in (Get-Content -LiteralPath $cfgFile)) {
                if ($cl -like 'HostPortDefault = *' -or $cl -like 'music_loadscreen_track = *') { continue }
                # 15 Sep 2026: 'snd_volbattle' keeps its line, its value becomes N (the digit token the entry
                # lines use). BAR luarules/gadgets/snd_battle_volume_controller.lua:50-52 writes
                # round(100 * cameraScale * unitDamagedScale) through Spring.SetConfigInt at its last 0.2 s
                # wall-clock tick; unitDamagedScale recovers by wall-clock dt after damage to a unit in view,
                # so the value is machine timing (78 in 92 retained gui runs, 86 in 47; a check reported on
                # 15 Sep 2026 ended at 77). The key staying is the footprint: a candidate that stops
                # writing it, or writes a new key, still moves the block. N3-002's proofs are headless
                # (ChkFootprintProbe, chkprobe/) and never carry this key.
                if ($cl -like 'snd_volbattle = *') { $cl = 'snd_volbattle = N' }
                $fpLines += "cfg $cl"
            }
        }
        # the hold acknowledgements the wrapper wrote for this leg (Scan-Captures) are its own, not the game's: gone
        # before the footprint lists what the game left in its write dir
        Get-ChildItem -LiteralPath $d -Filter 'chk_ack_*.txt' -File -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
        $entries = @()
        foreach ($fe in (Get-ChildItem -LiteralPath $d -Recurse -Force -ErrorAction SilentlyContinue)) {
            $rel = $fe.FullName.Substring($d.Length).TrimStart('\', '/') -replace '\\', '/'
            if ($rel -like 'demos/*.sdfz') { $rel = 'demos/*.sdfz' } else { $rel = $rel -replace '\d+', 'N' }
            if ($fe.PSIsContainer) { $rel = "$rel/" }
            $entries += $rel
        }
        foreach ($en in ($entries | Sort-Object -Unique)) { $fpLines += "entry $en" }
        $instDir = Join-Path $Install 'games\BAR.sdd'
        foreach ($ie in (Get-ChildItem -LiteralPath $instDir -Force -ErrorAction SilentlyContinue | Sort-Object Name)) {
            $fpLines += ('inst ' + $ie.Name + $(if ($ie.PSIsContainer) { '/' } else { '' }))
        }
        Set-Content -LiteralPath (Join-Path $outDir "$t-footprint.txt") -Value ($fpLines -join "`n") -NoNewline
        # Items 3/4 + the 9q view (16 Sep 2026): the capture stream '$t-cap.txt', one '#B CAPPERLEG <name>' block per
        # marker. Every measure is taken inside a region the game itself named in the marker and is an integer or a
        # verbatim OCR line, compared exactly against the baseline (Measure-Capture below). A leg that printed no
        # marker gets a loud marker line, never an empty block.
        if ($leg.capture) {
            Stop-OcrReader   # (6 Oct 2026: every read is taken at the capture; the reader ends before the collection)
            $capLines = @()
            # B4 / K18 (25 Sep 2026): the display samplers stopped and read at gui2's collection (every leg has exited by
            # then) - one block: a backward count per sampled window ('k18 backward <leg> <n>', sorted by leg). 30 Sep 2026
            # (review row 35): no floor line; the sample counts go to the console only (the check's sizing, dev time).
            if ($t -eq 'gui2' -and $script:k18s.Count -gt 0) {
                Set-Content -LiteralPath (Join-Path $outDir 'gui2-k18.stop') -Value 'stop' -NoNewline
                $k18txt = ''
                foreach ($kst in ($script:k18s.Keys | Sort-Object)) {
                    $ks = $script:k18s[$kst]
                    try { [void]$ks.ps.EndInvoke($ks.handle) } catch { Write-Host ("  [k18] display sampler {0}: {1}" -f $kst, $_.Exception.Message) }
                    $ks.ps.Dispose()
                    if (Test-Path -LiteralPath $ks.out) { $k18txt += (Get-Content -LiteralPath $ks.out -Raw) + "`n" }
                }
                $k18sum = 0; $k18lines = @()
                foreach ($kl in ($k18txt -split "`n")) {
                    if ($kl -match '^leg (\S+) samples (\d+) backward (\d+) repeats (\d+) torn (\d+)') {
                        Write-Host ("  [k18] {0}: samples {1} backward {2} repeats {3} torn {4}" -f $Matches[1], $Matches[2], $Matches[3], $Matches[4], $Matches[5])
                        $k18lines += ("k18 backward {0} {1}" -f $Matches[1], $Matches[3]); $k18sum += [int]$Matches[2]
                    }
                }
                Write-Host ("  [k18] samples over the check: {0} (the floor the check is sized to: 2996)" -f $k18sum)
                if ($k18lines.Count -gt 0) { $capLines += @('#B CAPPERLEG k18') + ($k18lines | Sort-Object) }
                else { $capLines += @('#B CAPPERLEG k18', 'k18-UNAVAILABLE the display sampler wrote no line') }
                $script:k18s = @{}
            }
            $marks = $(if ($script:capMarks.ContainsKey($t)) { $script:capMarks[$t] } else { @() })
            foreach ($m in $marks) {
                $capLines += ("#B CAPPERLEG " + $m.name)
                foreach ($fld in ($m.fields -split ' ')) { if ($fld) { $capLines += ("mark " + $fld) } }
                $png = Join-Path $outDir ("{0}-cap-{1}.png" -f $t, $m.name)
                if ($m.ok -and $m.lines) { $capLines += @($m.lines) }   # measured at the capture (Capture-And-Measure)
                elseif ($m.ok -and (Test-Path -LiteralPath $png)) { $capLines += (Measure-Capture $png $m.name $m.fields) }
                else { $capLines += 'png MISSING' }
            }
            if ($capLines.Count -eq 0) { $capLines = @('#B CAPPERLEG none', 'cap-UNAVAILABLE no capture marker was seen') }
            Set-Content -LiteralPath (Join-Path $outDir "$t-cap.txt") -Value ($capLines -join "`n") -NoNewline
        }
        # P1-7: CONFIG-METADATA BLOCK. Closes the whole P0-4 class - ten findings whose
        # coverage rests on a config key being ABSENT from the base engine. Absence was
        # only ever demonstrated ON BASE, so a candidate that DECLARES one of those keys
        # silently invalidated the claim and nothing in the run could tell.
        #
        # --list-config-vars (SpringApp.cpp:138, :518) dumps the metadata map as
        # deterministically-ordered JSON. MEASURED on the base binary: 320 keys, and all
        # five keys the legs write are ABSENT - CobPredecode, SimDrawOverlap,
        # SimDrawFreeRun, SimDrawContinuous, LuaAllocLimitMB. A candidate declaring any of
        # them now changes a RECORDED VALUE.
        #
        # ONLY key/type/defaultValue/safemodeValue/deprecated are digested.
        # declarationFile and declarationLine are DELIBERATELY DROPPED: they would turn
        # this into a line-number canary that fails on any edit above a CONFIG() macro,
        # which is the acceptance test's "would a legitimate improvement trip this?" -
        # yes, every time. `description` is dropped for the same reason: it is prose.
        #
        # ONE LEG ONLY, and DECLARED into the cross-leg exemption bucket rather than
        # slipped into it. P1-12 found that bucket had grown from PERLEG to five prefixes
        # with no entry ever written down; this is the first entry that follows the rule
        # PLAN.md states.
        #   WHY EXEMPT: collected on h1 alone, so Compare-Legs would report it "missing
        #   from h4" - a false failure, not a real disagreement.
        #   WHY ONE LEG: config metadata is a property of the BINARY. MEASURED, not
        #   assumed: spring-base-headless.exe and spring-base.exe expose the SAME 320
        #   keys, zero different in either direction. Four copies would be a block that
        #   cannot fail cross-leg - a vacuous collector, the fault P2-14 was about.
        #   WHAT IT COSTS: cross-leg localisation only. The block is still compared
        #   against h1's own baseline every run, which is where its whole value is.
        # One extra launch, no game, ~1s.
        if ($t -eq 'h1') {
            try {
                $cvPsi = New-Object System.Diagnostics.ProcessStartInfo
                $cvPsi.FileName = (Join-Path $Install $leg.exe)
                $cvPsi.WorkingDirectory = $Install
                # ISOLATED for the same reason as the replay above. This one only dumps
                # metadata and exits, but it still initialises the data dir and writes an
                # infolog into it if left un-isolated.
                $cvWd = Join-Path $outDir 'configvars-writedir'
                New-Item -ItemType Directory -Force -Path $cvWd | Out-Null
                $cvPsi.Arguments = ('--isolation --isolation-dir "{0}" --write-dir "{1}" --list-config-vars' `
                                    -f $Install, $cvWd)
                $cvPsi.UseShellExecute = $false
                $cvPsi.RedirectStandardOutput = $true
                $cvPsi.CreateNoWindow = $true
                $cvP = [System.Diagnostics.Process]::Start($cvPsi)
                # ReadToEnd() returns only when the child closes stdout, i.e. when it
                # exits - so the 60s cap and the Kill() below it were unreachable dead code
                # if this ever hung. It was the last unbounded wait in the wrapper, and
                # under the harness a hang pins a whole bucket until the 6-hour deadline.
                $cvTask = $cvP.StandardOutput.ReadToEndAsync()
                if (-not $cvTask.Wait(60000)) { $cvP.Kill() }
                $cvRaw = $(if ($cvTask.IsCompletedSuccessfully) { $cvTask.Result } else { '' })
                if (-not $cvP.WaitForExit(60000)) { $cvP.Kill() }
                $cvJson = $cvRaw | ConvertFrom-Json
                $sb = New-Object System.Text.StringBuilder
                [void]$sb.AppendLine('#B CONFIGMETAPERLEG 0')
                foreach ($k in ($cvJson.PSObject.Properties.Name | Sort-Object -CaseSensitive)) {
                    $v = $cvJson.$k
                    $ty = if ($null -ne $v.type)          { [string]$v.type }          else { '-' }
                    $dv = if ($null -ne $v.defaultValue)  { [string]$v.defaultValue }  else { '-' }
                    $sv = if ($null -ne $v.safemodeValue) { [string]$v.safemodeValue } else { '-' }
                    $dp = if ($null -ne $v.deprecated)    { '1' }                      else { '0' }
                    [void]$sb.AppendLine(('cfgmeta {0} {1} {2} {3} {4}' -f $k, $ty, $dv, $sv, $dp))
                }
                Set-Content -LiteralPath (Join-Path $outDir "$t-configmeta.txt") `
                            -Value $sb.ToString() -NoNewline
            } catch {
                # A metadata dump that cannot be produced must not pass silently: write a
                # marker so the block EXISTS and DIFFERS from the baseline, rather than
                # vanishing into a missing file that reads as "nothing to compare".
                Set-Content -LiteralPath (Join-Path $outDir "$t-configmeta.txt") `
                            -Value "#B CONFIGMETAPERLEG 0`ncfgmeta-UNAVAILABLE $($_.Exception.Message)`n" -NoNewline
            }
        }
        # A pinned file that fails to LOAD is its own failure mode: the engine runs
        # to the wrapper timeout because the gadget owns quitforce. Name it rather
        # than letting it read as a generic timeout.
        Close-Pump $t
        $con = Join-Path $outDir "$t-console.txt"
        $loadFail = (Test-Path $con) -and (Select-String -LiteralPath $con -Pattern 'Failed to load: chk3_' -Quiet)
        if     ($loadFail)        { $ran[$t] = 'FAIL-PINLOAD' }
        elseif ($null -eq $code)  { $ran[$t] = 'FAIL-NOEXITCODE' }
        elseif ($code -ne 0)      { $ran[$t] = "FAIL-EXIT($code)" }
        elseif (-not $have)  { $ran[$t] = 'FAIL-NORESULTS' }
        else                 { $ran[$t] = 'RAN' }
        Write-Host ("  [{0}] {1}  exit={2}  dumps={3}" -f $t, $ran[$t], $code, $di)
    }

    if (-not (Unstage-Pins)) { Write-Host 'TAMPERED: pinned-file hash mismatch (post-run)'; exit 2 }

    # P1-16: ASSERT THE RUN CONDITIONS MATCH WHAT WAS ASKED FOR.
    # A requirement given in words at the start of this project - turn CPU pinning off -
    # survived 463 runs without ever being applied, and no gate could have caught it. The
    # config was written, the engine ignored it, every run passed, and the harness spent
    # its whole life pinned to one logical CPU. Intent and effect were never compared.
    #
    # Only keys the ENGINE ITSELF ECHOES are checked, and the check is that its echoed
    # value equals ours. MEASURED: it echoes ThreadPinPolicy, WorkerThreadCount,
    # PathingThreadCount, HangTimeout and HostPortDefault on the headless legs, plus the
    # display keys on gui - 5 to 8 of the 62-68 we write. Asserting on all of them would
    # fail on every run for keys the engine never prints, which is a false-failure
    # generator, not a gate.
    #
    # The affinity assertion is DERIVED FROM THE CFG, not hardcoded: if we asked for
    # ThreadPinPolicy = 0 then the engine must report no pin. Hardcoding the expected
    # string would decouple the check from the intent again, which is the original fault.
    $condFail = @()
    # 1 Oct 2026: a rendered leg that exited normally must have had its window isolated (the styles applied and the OS
    # hit-test never answering the game window) - else the run's conditions are not the intended ones
    foreach ($t in @('gui', 'gui2', 'gui3')) {
        if (-not $procs.ContainsKey($t) -or $null -eq $procs[$t]) { continue }
        $code = $null; try { $code = $procs[$t].ExitCode } catch { $code = $null }
        if ($code -ne 0) { continue }
        if (-not $script:isolated.ContainsKey($t)) { $condFail += ("{0}: input isolation never applied (no window seen)" -f $t); continue }
        $iso = $script:isolated[$t]
        if (-not $iso.applied -or $iso.hitTestGame -gt 0) { $condFail += ("{0}: input isolation failed (applied {1}, hit-test answered the game window {2} of {3} polls)" -f $t, $iso.applied, $iso.hitTestGame, $iso.polls) }
    }
    foreach ($leg in $legs) {
        $cfgP = Join-Path $outDir "$($leg.tag).cfg"
        $conP = Join-Path $outDir "$($leg.tag)-console.txt"
        if (-not ((Test-Path $cfgP) -and (Test-Path $conP))) { continue }
        $con = Get-Content -LiteralPath $conP -Raw
        foreach ($line in (Get-Content -LiteralPath $cfgP)) {
            if ($line -notmatch '^\s*([A-Za-z]\w*)\s*=\s*(.*?)\s*$') { continue }
            $k = $Matches[1]; $v = $Matches[2]
            $m = [regex]::Match($con, ('\]\s+' + [regex]::Escape($k) + ' = (.*)'))
            if (-not $m.Success) { continue }        # engine does not echo this key
            $got = $m.Groups[1].Value.Trim()
            if ($got -ne $v) {
                $condFail += "$($leg.tag): asked $k = $v, engine reports $k = $got"
            }
        }
        # PINNING MUST BE OFF. UNCONDITIONAL, and the first version of this check was
        # guarded on '$con -match ThreadPinPolicy = 0' - which made it VACUOUS FOR THE
        # EXACT HISTORY IT EXISTS TO PREVENT. Measured over every retained run directory:
        #     468 runs  affinity 0x40000000 (PINNED)  and NO ThreadPinPolicy in the cfg
        #      18 runs  affinity 0x00000000 (free)    and the key present
        # In all 468 the key was absent, so a guard on the key would have stayed silent
        # through every one of them. The operator's requirement was "pinning off", stated
        # in words; the assertion has to check the EFFECT, never a config key that was
        # itself the thing missing. If pinning is ever wanted deliberately, changing this
        # assertion is the correct friction.
        $aff = [regex]::Match($con, 'Main thread affinity requested as (\S+)')
        if (-not $aff.Success) {
            $condFail += "$($leg.tag): engine never reported main-thread affinity"
        } elseif ($aff.Groups[1].Value -ne '0x00000000') {
            $condFail += ("$($leg.tag): MAIN THREAD IS PINNED - affinity " +
                          $aff.Groups[1].Value + ", expected 0x00000000")
        }
        if ($con -notmatch 'Main thread CPU affinity not set') {
            $condFail += "$($leg.tag): main thread CPU affinity WAS set"
        }

        # P4-25: RECORD what the engine said in-game, by kind. NOT A GATE.
        # 23 of 1,268 retained leg-files carry an in-game Lua error and six carry
        # over a thousand; finding that took a grep across every console on disk.
        # Turning an intermittent signal into a verdict is the P2-14 mistake, so
        # nothing here decides anything - it only stops the question needing a
        # corpus-wide search to ask.
        # f>=0 only: the load phase is a different population (WeaponDefs,
        # featuredefs, yardmap, IsPathOnSpinningDisk) and none of it is a refused
        # command or a thrown callin. Digits normalised out so kinds collapse.
        $diag = @{}
        foreach ($dm in [regex]::Matches($con, '\[f=(\d+)\] (Warning|Error): (.*)')) {
            $kind = $dm.Groups[2].Value + ': ' + ($dm.Groups[3].Value -replace '\d+', 'N')
            if ($diag.ContainsKey($kind)) { $diag[$kind]++ } else { $diag[$kind] = 1 }
        }
        $dlines = @($diag.GetEnumerator() | Sort-Object -Property Value -Descending |
                    ForEach-Object { '{0,6}  {1}' -f $_.Value, $_.Key })
        Set-Content -LiteralPath (Join-Path $outDir "$($leg.tag)-diagnostics.txt") -Value ($dlines -join "`n")
        # R1-082 (6 Sep 2026): the ERROR kinds alone, as a compared per-leg block. Measured
        # stable before being compared: 20 base-engine leg files (five runs, four legs) all hold
        # exactly one Error kind ('[ResortProfilesRaw] timer with hash N wasn't registered', 1)
        # and no Lua error; Warning kinds vary run to run (LoadSoundFile) and stay in the
        # uncompared diagnostics file above. Sorted by count then text so the order is a
        # function of the content, not of hashtable enumeration. A candidate that raises a Lua
        # error in stock content adds a '[LuaRules::RunCallInTraceback] ...' kind here.
        # Lines are 'err <count> <kind>': the record-kind token the wrapper attributes moved
        # lines by is the first word, and a bare count made the kind read as '1' (measured on
        # the R1-082 build's first run, 'diagerr[1=1]').
        # 24 Sep 2026 (B29's pin): the stock engine's profiler line 'Error: [ResortProfilesRaw] timer with hash N
        # wasn't registered' is counted 2 in nearly every gui run and 1 in a few (1 in the pin of 23:42, 2 in its
        # check; 1 in the five runs of the note above) - a wall-clock count of the reference engine's own profiler
        # ('debug 1' on the gui leg), not a record: that one kind is left out; every other Error kind stays with its count.
        $errLines = @($diag.GetEnumerator() | Where-Object { $_.Key -like 'Error: *' -and $_.Key -notlike 'Error: `[ResortProfilesRaw`]*' } |
                      Sort-Object -Property @{e={$_.Value}; Descending=$true}, @{e={$_.Key}; Descending=$false} |
                      ForEach-Object { 'err {0} {1}' -f $_.Value, $_.Key })
        Set-Content -LiteralPath (Join-Path $outDir "$($leg.tag)-diagerr.txt") -Value ((@('#B DIAGPERLEG 0') + $errLines) -join "`n") -NoNewline
        if ($dlines.Count -gt 0) {
            Write-Host ("  [{0}] in-game diagnostics: {1} kinds, {2} lines" -f
                        $leg.tag, $dlines.Count, ($diag.Values | Measure-Object -Sum).Sum)
        }
    }
    if ($condFail.Count -gt 0) {
        Write-Host 'RUN CONDITIONS DO NOT MATCH INTENT - refusing to trust this run:'
        foreach ($c in $condFail) { Write-Host "  $c" }
        Compact-RunDir $outDir
        exit 6
    }
}
finally {
    # Reap our own engine processes. Measured need: three spring-headless processes
    # from an earlier run were still alive 40 minutes later, stealing CPU and making
    # every subsequent timing meaningless (a solo gui load varied 22s to 95.5s). The
    # preflight refuses to START when the install is busy; this makes sure we are
    # never the reason it is busy.
    # SCOPE RULE: only processes this script started are ever killed - by PID, from
    # $procs. Never a name-based or image-based kill: an engine running from any other
    # install, or any unrelated process, is none of our business.
    foreach ($k in @($procs.Keys)) {
        $pr = $procs[$k]
        if ($pr -and -not $pr.HasExited) {
            Write-Host "  [$k] still running at teardown - killing"
            Stop-Process -Id $pr.Id -Force -ErrorAction SilentlyContinue
        }
    }
    # fault 2.8: the install must return to stock. Nothing of ours survives here.
    foreach ($p in $pins) { Remove-Item $p.dst -Force -ErrorAction SilentlyContinue }
    Remove-Item (Join-Path $Install 'chk3-startscript.txt') -Force -ErrorAction SilentlyContinue
}

# ---------------------------------------------------------------- replay playback (O123/A3F040)
# The NET view compares the server system-message text as STORED in the demo. A prefix injected
# at PLAYBACK would leave those bytes identical, so the rendered half needs the demo actually
# played back. Playback starts its own server (PreGame::StartServerForDemo) and the watcher
# joins as a spectator, which produces a set of system messages that exists ONLY in replay.
#
# 18s is measured, not guessed: 18s and 22s caps both captured exactly the four lines.
#
# 6 Sep 2026: ceiling raised from 75 s to 600 s (the legs' own TimeoutMinutes scale). The wait
# below is adaptive and stops the moment the lines exist, so the ceiling only ever binds when
# the playback is still loading: measured in runs-v3/20260906-015130-check, a check run made
# while the 12-copy sweep had the machine busy, the playback was still loading at t=73 s, the
# projection came back absent and h1 FAILed with 'MISSING block replay|#B RPLPERLEG 0' on a
# base engine (h4/h32/gui PASS, unloaded control runs reach the lines by t=28 s). A load-only
# FAIL with no verdict is the wrong direction; the wider ceiling costs nothing when the lines
# arrive. Interim measure: the operator intends to rework the run's process concurrency.
function Get-ReplayProjection([string]$demo, [string]$cfg, [string]$exe, [string]$rawOut, [int]$capSeconds = 600) {
    if (-not (Test-Path -LiteralPath $demo)) { return $null }
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $exe
    $psi.WorkingDirectory = $Install
    # ISOLATED like Start-Leg. Without these the replay writes to the user's data dir
    # (Documents\My Games\Spring), which breaks the scope rule and is a SHARED location
    # that concurrent runs would fight over - including its own ArchiveCache22.lua.
    # The write-dir hangs off the caller's own raw-log path, so it is per-run by
    # construction and nothing new becomes shared.
    $replayWd = Join-Path (Split-Path -Parent $rawOut) 'replay-writedir'
    New-Item -ItemType Directory -Force -Path $replayWd | Out-Null
    $psi.Arguments = ('--isolation --isolation-dir "{0}" --write-dir "{1}" --config "{2}" "{3}"' `
                      -f $Install, $replayWd, $cfg, $demo)
    $psi.UseShellExecute = $false
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $p = New-Object System.Diagnostics.Process
    $p.StartInfo = $psi
    # Same pumping as Start-Leg. Register-ObjectEvent was tried first and its action runs in
    # another scope, so the buffer it filled was not the one read back - empty capture, absent
    # file, no error. Fault #14 in miniature.
    $mk = { param($path) New-Object System.IO.FileStream(
                $path, [IO.FileMode]::Create, [IO.FileAccess]::Write,
                [IO.FileShare]::ReadWrite, 1, $true) }
    $oFs = & $mk $rawOut
    [void]$p.Start(); Set-GamePriority $p
    $ot = $p.StandardOutput.BaseStream.CopyToAsync($oFs)
    $et = $p.StandardError.BaseStream.CopyToAsync($oFs)
    # ADAPTIVE, not a fixed cap. A flat 18s was measured against a warm cache; in-run the
    # replay was still in InitNodeLayersThreaded at t=16.6s and got killed before a single
    # system message appeared, producing an absent projection and no error. Poll instead and
    # stop the moment the four lines exist, so the cost is only as long as it needs to be.
    # 4 Oct 2026: by Stopwatch - at 02:00 that day the local clock jumped an hour (daylight saving), which moves a
    # local-clock deadline by the jump; CFG-candidate-declares-a-new-config-key's playback, running at 02:00 in the sweep
    # trial, came back empty ('MISSING block replay|#B RPLPERLEG 0' on h1; its raw log was not kept)
    $replaySw = [Diagnostics.Stopwatch]::StartNew()
    # 2, not 4. The SPECTATOR pair is the replay-only information - the watcher joining the
    # playback server - and it arrives first. The ChkRunner pair that follows is the recorded
    # connection, whose text the NET view already compares byte-for-byte from the demo, so
    # waiting for it costs ~60s to re-observe something already covered.
    $want = 2
    while (-not $p.HasExited -and $replaySw.Elapsed.TotalSeconds -lt $capSeconds) {
        Start-Sleep -Milliseconds 500
        try {
            # MUST open with FileShare ReadWrite: the pump still holds this file, and
            # [IO.File]::ReadLines opens without sharing, so every poll threw, the catch
            # swallowed it, $seen never left 0 and the loop always ran to the ceiling -
            # which looked exactly like 'the messages took 75s to appear'.
            $seen = 0
            $rs = New-Object System.IO.FileStream($rawOut, [IO.FileMode]::Open,
                        [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
            $sr = New-Object System.IO.StreamReader($rs)
            while (-not $sr.EndOfStream) {
                $l = $sr.ReadLine()
                if ($l -match 'Connection attempt from|finished loading and is now ingame') { $seen++ }
            }
            $sr.Dispose(); $rs.Dispose()
            if ($seen -ge $want) { break }
        } catch { }
    }
    if (-not $p.HasExited) {
        # Kill by PID, only this process - the same scope rule every leg obeys.
        try { $p.Kill() } catch { }
        $p.WaitForExit(5000) | Out-Null
    }
    try { [void]$ot.Wait(3000); [void]$et.Wait(3000) } catch { }
    $oFs.Dispose()
    if (-not (Test-Path -LiteralPath $rawOut)) { return $null }
    $lines = @()
    foreach ($l in [IO.File]::ReadLines($rawOut)) {
        # R4: strip the wall-clock console prefix "[t=...][f=...] ", keep the message verbatim
        $m = [regex]::Match($l, '^\[t=[0-9:.]+\]\[f=-?\d+\]\s?(.*)$')
        $txt = if ($m.Success) { $m.Groups[1].Value } else { $l }
        # P2-1: the "-> Version:" line used to be admitted here deliberately, which put the
        # engine version string into a COMPARED block. Any candidate built from different
        # source then failed this block for a reason that is not behaviour. The other three
        # lines carry the replay-context system messages the finding is actually about.
        if ($txt -match '^(Connection attempt from|\s*-> Connection established|.*finished loading and is now ingame)') {
            $lines += $txt
        }
    }
    if ($lines.Count -eq 0) { return $null }
    return (@('#B RPLPERLEG 0') + $lines) -join "`n"
}

# ---------------------------------------------------------------- digest + compare
# RECORDED == COMPARED. This used to assign straight into a keyed dictionary, so any two
# blocks sharing a header line collapsed to one and the FIRST was discarded with no signal.
# Two collisions were live and neither was detectable by any comparison the harness makes,
# because baseline and candidate both pass through this same step and lose the same block:
#
#   frame: <minFrame>   /DumpState runs twice on the first frame of a window - once from the
#                       action handler (UnsyncedGameCommands.cpp:3712) and once from
#                       CGame::SimFrame (Game.cpp:1823). Measured on h1-dump855-858: 5
#                       headers over 736,830 lines but 4 digests, discarding lines
#                       31-206,073 - 28% of the file, including a full model table.
#   #B EVPERLEG all     '/luaui reload' at f=1400 fires widget:Shutdown, emitting the block
#                       once there and again at real shutdown. The surviving copy is 1,734
#                       lines of the constant 'PlayerChanged 0'; the discarded one held
#                       GamePaused, Console, RecvLuaMsg, SelectionChanged and
#                       UnsyncedHeightMapUpdate.
#
# Both are now kept, disambiguated by occurrence, so nothing is silently dropped - and the
# count is asserted rather than trusted. A mismatch throws: a block that was recorded and
# not compared is exactly the vacuous green this project exists to prevent.
function Get-LegDigests([string]$tag, [string]$dir) {
    $out = [ordered]@{}
    foreach ($f in (Get-ChildItem $dir -Filter "$tag-*.txt" | Sort-Object Name)) {
        if ($f.Name -like '*-console.txt' -or $f.Name -like '*-stderr.txt') { continue }
        $streamName = $f.Name -replace "^$tag-", '' -replace '\.txt$', ''
        $isClient = [bool](($legs | Where-Object { $_.tag -eq $tag } | Select-Object -First 1).client)
        $blocks = @([ChkDigest]::BlockDigests($f.FullName, $blockMarkers, $isClient))
        $seen = @{}
        foreach ($kv in $blocks) {
            $key = "$streamName|$($kv[0])"
            if ($seen.ContainsKey($key)) {
                $seen[$key] = $seen[$key] + 1
                $key = "$key ##$($seen[$key])"      # 2nd occurrence -> '... ##2'
            } else {
                $seen[$key] = 1
            }
            $out[$key] = $kv[1]
        }
        $added = @($out.Keys | Where-Object { $_ -like "$streamName|*" }).Count
        if ($added -ne $blocks.Count) {
            throw ("RECORDED != COMPARED in $($f.Name): $($blocks.Count) blocks present, " +
                   "$added digested. A block was recorded and never compared.")
        }
    }
    return $out
}

# Replay projection: uses the demo the h1 leg just wrote. Written as h1-replay.txt so the
# EXISTING block machinery digests and compares it - no new compare path, no new place to be
# vacuously green. Absent demo or a playback that produces nothing leaves the file absent, and
# the missing block then fails the comparison, which is the correct direction to fail in.
if ($ran['h1'] -eq 'RAN') {
    $h1Demo = @(Get-ChildItem -LiteralPath (Join-Path $legRoot 'h1\demos') -Filter '*.sdfz' `
                -ErrorAction SilentlyContinue | Sort-Object LastWriteTime)
    if ($h1Demo.Count -gt 0) {
        # R1-023 (7 Sep 2026): the FIRST demo is the full game; the last one is the second game's.
        $rp = Get-ReplayProjection $h1Demo[0].FullName (Join-Path $outDir 'h1.cfg') `
                                   (Join-Path $Install $HeadlessExe) `
                                   (Join-Path $outDir 'h1-replayraw.log')
        if ($rp) { Set-Content -LiteralPath (Join-Path $outDir 'h1-replay.txt') -Value $rp -NoNewline }
    }
}

$digests = @{}
foreach ($leg in $legs) { if ($ran[$leg.tag] -eq 'RAN') { $digests[$leg.tag] = Get-LegDigests $leg.tag $outDir } }

if ($Mode -eq 'baseline') {
    foreach ($leg in $legs) { if ($ran[$leg.tag] -ne 'RAN') { Write-Host "BASELINE INCOMPLETE ($($leg.tag)) - not storing"; exit 1 } }
    New-Item -ItemType Directory -Force -Path $expectedDir | Out-Null
    foreach ($leg in $legs) {
        $lines = $digests[$leg.tag].GetEnumerator() | ForEach-Object { "$($_.Key)`t$($_.Value)" }
        Set-Content (Join-Path $expectedDir "$($leg.tag).digests") $lines
        foreach ($f in (Get-ChildItem $outDir -Filter "$($leg.tag)-*.txt")) {
            if ($f.Name -notlike '*console*' -and $f.Name -notlike '*stderr*') {
                # 7 Sep 2026: the copy of a 250 MB results file failed three times with 'The requested
                # operation cannot be performed on a file with a user-mapped section open' (something
                # else - an indexer or a git read - had the previous baseline file mapped while it was
                # being replaced). A failed store leaves baseline-v3 mixed and the next check TAMPERED,
                # so retry a few times before giving up; the error is transient.
                $copied = $false
                for ($try = 1; $try -le 8 -and -not $copied; $try++) {
                    try { Copy-Item $f.FullName (Join-Path $expectedDir $f.Name) -Force -ErrorAction Stop; $copied = $true }   # dev-side raw, NEVER shipped
                    catch { Write-Host ("  baseline copy of {0} failed (try {1}): {2}" -f $f.Name, $try, $_.Exception.Message); Start-Sleep -Seconds 2 }
                }
                if (-not $copied) { throw ("baseline copy of {0} failed after 8 tries" -f $f.Name) }
            }
        }
    }
    foreach ($p in $pins) { Copy-Item $p.src (Join-Path $expectedDir ((Split-Path $p.src -Leaf) + '.frozen')) -Force }
    ($pins | ForEach-Object { "$($_.hash)  $(Split-Path $_.src -Leaf)" }) | Set-Content (Join-Path $expectedDir 'pins.sha256')
    Write-Host "BASELINE STORED ($wall s) - bless only after review"
    Write-Census
    Compact-RunDir $outDir
    exit 0
}

function Compare-ToExpected([string]$tag) {
    # Sealed: the compiled wrapper holds these encrypted and hands them over in memory.
    # Nothing is read from baseline-v3 and nothing touches disk.
    if ($null -ne $SealedExpected -and $SealedExpected.Contains($tag)) {
        $e = $SealedExpected[$tag]
    } else {
        $exp = Join-Path $expectedDir "$tag.digests"
        if (-not (Test-Path $exp)) { return @{ ok=$false; why='no expected digests (run baseline first)' } }
        $e = [ordered]@{}
        foreach ($l in (Get-Content $exp)) { $kv = $l -split "`t", 2; if ($kv.Count -eq 2) { $e[$kv[0]] = $kv[1] } }
    }
    # This used to return on the FIRST mismatching key. The verdict was right, but the
    # report was one block long, so nothing could say whether a difference was confined to
    # one stream or spread across all of them - and that distinction is what every
    # adjudication downstream turns on. It now scores the whole set and reports the spread;
    # the verdict is unchanged, still FAIL on any difference at all.
    $g = $digests[$tag]
    $missing = @(); $differs = @(); $extra = @()
    # R1-078 / R1-085 (6 Sep 2026): '#B RUNS*' blocks (RUNSNET 33, RUNSDUMP <frames>) are
    # compared only BETWEEN the runs of this binary (Compare-Legs); they are never compared
    # against the baseline, on either side, because their value is defined by the binary's
    # own write order and container order, which a behaviour-preserving change may alter.
    # (Id 33 is ALSO still emitted as '#B NETPERLEG 33', which this comparison does see -
    # the per-leg checksum comparison every retained declaration names; see NetProjection.)
    foreach ($k in $e.Keys) {
        if (Is-RunsOnly $k) { continue }
        if (-not $g.Contains($k))      { $missing += $k }
        elseif ($g[$k] -ne $e[$k])     { $differs += $k }
    }
    foreach ($k in $g.Keys) { if ((-not (Is-RunsOnly $k)) -and (-not $e.Contains($k))) { $extra += $k } }

    if ($missing.Count -or $differs.Count -or $extra.Count) {
        # Per-stream spread: the part before '|' is the stream the block came from.
        $byStream = @{}
        foreach ($k in ($missing + $differs + $extra)) {
            $s = ($k -split '\|', 2)[0]
            $byStream[$s] = 1 + $(if ($byStream.ContainsKey($s)) { $byStream[$s] } else { 0 })
        }
        $spread = (($byStream.GetEnumerator() | Sort-Object -Property @{e={$_.Value}} -Descending |
                    ForEach-Object { "$($_.Key)=$($_.Value)" }) -join ' ')
        # Moved record kinds per stream, from the raw stream files (dev-side: the raw baseline
        # copies exist only in baseline-v3, never in the sealed wrapper). Attribution, not verdict.
        $kinds = @()
        foreach ($s in ($byStream.Keys | Sort-Object)) {
            $expRaw = Join-Path $expectedDir "$tag-$s.txt"; $gotRaw = Join-Path $outDir "$tag-$s.txt"
            if ((Test-Path -LiteralPath $expRaw) -and (Test-Path -LiteralPath $gotRaw)) {
                $mk = [ChkDigest]::MovedKinds($expRaw, $gotRaw, ($s -like 'dump*'))
                if ($mk) { $kinds += "$s[$mk]" }
            }
        }
        $kindsText = if ($kinds.Count) { '  kinds: ' + ($kinds -join ' ') } else { '' }
        $first = if ($missing.Count) { "MISSING block '$($missing[0])' (short output = FAIL)" }
                 elseif ($differs.Count) { "block '$($differs[0])' differs" }
                 else { "EXTRA block '$($extra[0])'" }
        # 7 Sep 2026: the checksum-only pattern, named neutrally. Applies ONLY when every
        # differing block is the per-leg id 33 line and nothing is missing or extra - so a
        # missing stream, a marker line in '#B NETSEQ 33', or any other record keeps its own
        # verdict text. Still a FAIL. The engine's checksum hashes the sequence of instrumented
        # writes, so a write reorder, a value that reverted before the next checkpoint, or a
        # differently built binary all produce exactly this pattern; the wrapper does not guess
        # which, the operator establishes it.
        $idOnly = ($missing.Count -eq 0 -and $extra.Count -eq 0 -and $differs.Count -gt 0 -and
                   @($differs | Where-Object { $_ -notmatch '\|#B NETPERLEG 33$' }).Count -eq 0)
        $label = if ($idOnly) { 'ID 33 checksum differs; other compared records match. Cause not established. ' } else { '' }
        return @{ ok=$false
                  why    = ($label + ("$first  [{0} differ, {1} missing, {2} extra of {3}; by stream: {4}]" -f
                            $differs.Count, $missing.Count, $extra.Count, $e.Count, $spread) + $kindsText)
                  block  = $(if ($differs.Count) { $differs[0] } else { $null })
                  differs = $differs; missing = $missing; extra = $extra }
    }
    return @{ ok=$true; why="$($e.Count) blocks identical" }
}

# PLAN 5: per-leg streams are compared against that leg's own expected values only,
# NEVER across legs - they exist to prove the leg matrix is live, so by construction
# they differ between legs.
#
# P1-12 CORRECTION. This comment used to read: "The bucket is closed and frozen: exactly
# the blocks whose key starts with '#B PERLEG'. Nothing else may enter it, because every
# field placed here is exempted from cross-leg comparison, and cross-leg disagreement is
# the only collector for FW-W11, O072 and OC-C11e." Both sentences were false, and the
# second was repeated in PLAN.md:455 and twice in v3-coverage.md.
#
#  - NOT CLOSED. Is-PerLeg below matches '#B [A-Z]*PERLEG', so GUIPERLEG, NETPERLEG,
#    EVPERLEG and RPLPERLEG all joined after the comment was written. MEASURED on the
#    current baseline: 1,134 of 6,614 digest keys (17.1%) are exempt - PERLEG 884,
#    GUIPERLEG 224, NETPERLEG 16, EVPERLEG 8, RPLPERLEG 1, CONFIGMETAPERLEG 1.
#    Was 1,133 of 6,573 and went stale across ONE re-baseline - a number outliving
#    the artefact it describes, in the comment correcting that exact fault.
#    GUIPERLEG 224, NETPERLEG 16, EVPERLEG 8, RPLPERLEG 1. The predicate on the next
#    line always contradicted the sentence above it.
#  - NOT THE ONLY COLLECTOR, and not a collector at all in the sense meant. Leg
#    agreement CANNOT FIRE FIRST: every leg, PERLEG blocks included, is compared against
#    its own baseline before Compare-Legs runs, so a candidate that changes a leg fails
#    that comparison. MEASURED (P0-5): re-digesting the h1 leg ALONE in the injection
#    gate's own runs gives 691 differing blocks for O072, 869 for O081 and 420 for
#    game-pipeline#4/#5 - all three FAIL in -Mode quick on one headless leg with no
#    cross-leg comparison at all.
#
# What the exemption actually costs is cross-leg LOCALISATION, not detection. Placing a
# block here is still a real reduction and still needs justifying - but the thing being
# given up is the ability to say WHICH leg diverged, not the ability to notice.
$script:legCompared = @{}
function Is-PerLeg([string]$key) { return $key -match '\|#B [A-Z]*PERLEG ' }
# R1-078 / R1-085 (6 Sep 2026): the between-runs-only bucket. '#B RUNS*' blocks are compared by
# Compare-Legs (they are not PERLEG) and skipped by Compare-ToExpected. Declared here, next to the
# per-leg predicate, so the two exemptions live in one place.
function Is-RunsOnly([string]$key) { return $key -match '\|#B RUNS' }

function Compare-Legs([string]$a, [string]$b, [switch]$SkipRuns, [string[]]$Streams, [string]$SkipBlocks) {
    if (-not ($digests.ContainsKey($a) -and $digests.ContainsKey($b))) { return "LEGS ${a}/${b}: not comparable" }
    $da = $digests[$a]; $db = $digests[$b]
    $n = 0
    foreach ($k in $da.Keys) {
        if (Is-PerLeg $k) { continue }
        if ($SkipRuns -and (Is-RunsOnly $k)) { continue }   # R1-031: the sv leg's demo starts at the save
        if ($Streams -and ($Streams -notcontains ($k -split '\|', 2)[0])) { continue }   # client pair: named streams only
        if ($SkipBlocks -and ($k -match $SkipBlocks)) { continue }   # client pair: hc/h1 without the deep blocks (see below)
        # The count is recorded BEFORE returning on a mismatch. Returning early without it
        # printed "blocks compared:" with nothing after it, which is exactly the ambiguity
        # the count exists to remove: a real disagreement at block 41 then looked identical
        # to a collector that compared nothing at all.
        if (-not $db.Contains($k)) {
            $script:legCompared["$a/$b"] = "$n-then-missing"
            return "LEGS ${a}/${b}: '$k' missing from $b (after $n identical)"
        }
        if ($da[$k] -ne $db[$k]) {
            $script:legCompared["$a/$b"] = "$n-then-differs"
            return "LEGS ${a}/${b}: first differing block '$k' (after $n identical)"
        }
        $n++
    }
    if ($n -eq 0) { return "LEGS ${a}/${b}: NO comparable blocks - leg agreement would be vacuous" }
    # Report the count. A leg-agreement collector that silently compares nothing is
    # indistinguishable from one that passes, which is the failure mode this project
    # exists to prevent - so the number is printed on every run, not just on failure.
    $script:legCompared["$a/$b"] = $n
    return $null
}

if ($Mode -eq 'quick') {
    Write-Host '*** INCOMPLETE-QUICK-TEST: one headless leg - NEVER a full green pass ***'
    if ($ran['h1'] -ne 'RAN') { Write-Host "QUICK RESULT: $($ran['h1'])"; exit 1 }
    $c = Compare-ToExpected 'h1'
    Write-Host ("QUICK (incomplete): " + $(if ($c.ok) {'pass-so-far'} else {'FAIL'}) + " - $($c.why)  [${wall}s]")
    exit ($(if ($c.ok) { 0 } else { 1 }))
}

$overall = $true
foreach ($leg in $legs) {
    $t = $leg.tag
    if ($ran[$t] -ne 'RAN') { Write-Host "  ${t}: FAIL ($($ran[$t]))"; $overall = $false; continue }
    $c = Compare-ToExpected $t
    Write-Host ("  ${t}: " + $(if ($c.ok) {'PASS'} else {'FAIL'}) + " - $($c.why)")
    if (-not $c.ok) {
        $overall = $false
        if ($c.block) {   # localisation from the dev-side raw baseline (never shipped)
            $parts = $c.block -split '\|', 2
            $expRaw = Join-Path $expectedDir "$t-$($parts[0]).txt"
            $gotRaw = Join-Path $outDir      "$t-$($parts[0]).txt"
            if ((Test-Path $expRaw) -and (Test-Path $gotRaw)) {
                Write-Host ("      " + [ChkDigest]::FirstDiffLine($expRaw, $gotRaw, $parts[1], $blockMarkers, [bool](($legs | Where-Object { $_.tag -eq $t } | Select-Object -First 1).client)))
            }
        }
    }
}
foreach ($pair in @(@('h1','h4'), @('h1','h32'), @('h1','gui'))) {
    if ($legsListed.Count -and -not (($legsListed -contains $pair[0]) -and ($legsListed -contains $pair[1]))) {
        Write-Host ('  (skipped) LEGS {0}/{1}: not both listed in -LegList' -f $pair[0], $pair[1]); continue
    }
    $m = Compare-Legs $pair[0] $pair[1]
    if ($m) { Write-Host "  $m"; $overall = $false }
}
# R1-031 (7 Sep 2026): the sv leg's VERDICT is its own per-leg comparison above (a deterministic
# loaded game against the loaded game of the baseline). Its agreement with h1 is printed as
# INFORMATION, never as a verdict: measured on the base engine (control runs-v3/20260907-185930-check,
# save at f=4260, sv window 4261-4800), the creg load is not lossless - in every S/U checkpoint from
# 4320 on the dead team 0 comes back with isDead 0 and a 2461-unit cap where the continuing game
# holds 0 / 0 ('t 0 ... 0 0 1' -> '... 0 2461 0') and the wind line ('w') differs; in every SD/UD
# checkpoint the piece and weapon transforms of the same units differ ('pc' 168-184 lines, 'wpn'
# 16-20); from S 4560 the position of unit 4905 (team 12, present from S 4560; 'u', 'ori') and from
# S 4680 the 46 late-corner features ('f', and 'fori' at S 4800) differ. On the unsynced side the
# freshly loaded LuaUI starts with WidgetInit (EVNET 4320), its L blocks hold 26 'ids' lines where
# h1 holds 178 'u' lines, its EV blocks lack h1's UnitCmdDone / UnitCreated / UnitEnteredLos lines,
# the 'path' node counts differ (34 vs 31) and one pick-grid sample reads ground where h1 reads
# unit 30690. The sv leg is the LEFT side
# (every block it has must exist in h1) and its '#B RUNS*' blocks are a different stream by
# construction (the demo starts at the save).
if ($digests.ContainsKey('sv') -and $digests.ContainsKey('h1')) {
    $m = Compare-Legs 'sv' 'h1' -SkipRuns
    Write-Host ("  (info) LEGS sv/h1: " + $(if ($m) { $m -replace '^LEGS sv/h1: ', '' } else { 'every sv block identical in h1' }) +
                " - information only, the base engine's creg load is not lossless (see the R1-031 note above)")
}
# R1-009 / N2-015 / N2-029 (7 Sep 2026): the client pair's agreement arms, SYNCED stream only
# (chk_results). The spectator client's LuaUI sees the whole map (full view) and receives the host's
# unsynced messages on net-timed frames, so its unsynced records are a different surface, compared
# per-leg against its own baseline above. c1 (quits at f=330) and c2 (rejoined, resimulated from
# frame 0 out of the host's packet cache) are the LEFT side against their host hc; hc against h1 is
# the two-player game's sim against the one-player legs'.
foreach ($pair in @(@('c1','hc'), @('c2','hc'))) {
    if (-not ($digests.ContainsKey($pair[0]) -and $digests.ContainsKey($pair[1]))) { continue }
    $m = Compare-Legs $pair[0] $pair[1] -SkipRuns -Streams @('chk_results')
    if ($m) { Write-Host "  $m"; $overall = $false }
}
# hc/h1 is a VERDICT on every synced block except the deep ones: measured 7 Sep 2026
# (runs-v3/20260907-082824-baseline), the two-player game's '#B SD' blocks differ from h1's in exactly
# one line each - BAR's per-player rules param 'grp player_1_readyState=-1', which a game with a second
# listed player legitimately carries - and in nothing else. The deep blocks are compared per-leg
# against hc's own baseline and against c2 (c2/hc above); their hc/h1 difference is printed as
# information so a change in it is still seen.
if ($digests.ContainsKey('hc') -and $digests.ContainsKey('h1')) {
    $m = Compare-Legs 'hc' 'h1' -SkipRuns -Streams @('chk_results') -SkipBlocks '\|#B SD '
    if ($m) { Write-Host "  $m"; $overall = $false }
    $sdDiff = 0; $sdAll = 0
    foreach ($k in $digests['hc'].Keys) {
        if ($k -notmatch '^chk_results\|#B SD ') { continue }
        $sdAll++
        if (-not $digests['h1'].Contains($k) -or $digests['hc'][$k] -ne $digests['h1'][$k]) { $sdDiff++ }
    }
    Write-Host ("  (info) LEGS hc/h1 deep blocks: {0} of {1} differ - information only, the two-player game's rules params carry player_1_readyState (see the note above)" -f $sdDiff, $sdAll)
}
Write-Host ("  leg-agreement blocks compared: " +
    (($legCompared.GetEnumerator() | Sort-Object Name | ForEach-Object { "$($_.Key)=$($_.Value)" }) -join ' '))
Write-Host ("OVERALL: " + $(if ($overall) {'PASS'} else {'FAIL'}) + "   [${wall}s wall]")
# A PASS needs no evidence kept; a FAIL is useless without it, so it is never deleted and its
# location is always printed rather than left for the operator to find.
if ($overall -and $CleanOnPass) {
    Remove-Item -LiteralPath $outDir -Recurse -Force -ErrorAction SilentlyContinue
} elseif (-not $overall) {
    Write-Host "  evidence kept: $outDir"
}
if (-not ($overall -and $CleanOnPass)) { Compact-RunDir $outDir }
exit ($(if ($overall) { 0 } else { 1 }))
