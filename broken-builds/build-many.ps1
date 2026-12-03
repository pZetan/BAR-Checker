# build-many.ps1 - patch SEVERAL engine source files for one broken build, build the requested target, harvest the exe
# into the case dir, restore every source (build-one.ps1's mechanics - backup -> patch -> touch -> build -> harvest ->
# restore -> touch - over a list of files). 30 Sep 2026: for the faults whose defect spans two files (a callin's entry
# and the getter it must affect, a kill and its notification).
#
# Builds from THIS project only: <repo>\engine-src + engine-build.
#
# Usage:
#   build-many.ps1 -CaseDir <broken-builds\NAME> -Spec <fault-patch.ps1> [-Target headless|spring|both]
# The declaration's 'changes' entry is an array of @{ file = 'rts\...\X.cpp'; find = @(..); repl = @(..) } (or findFile /
# replFile: file names beside the declaration holding the anchor and the replacement, 30 Sep 2026) (each anchor
# must occur exactly once in that file as patched so far); a declaration without 'changes' uses its file / find / repl.
param(
    [Parameter(Mandatory)] [string] $CaseDir,
    [Parameter(Mandatory)] [string] $Spec,
    [ValidateSet('headless','spring','both')] [string] $Target = 'headless'
)
$ErrorActionPreference = 'Stop'
$proj   = Split-Path -Parent $PSScriptRoot          # the repo root
$engine = Join-Path $proj 'engine-src'
$bdir   = Join-Path $proj 'engine-build'
$cmake  = if ($env:CMAKE_EXE) { $env:CMAKE_EXE } else { 'cmake' }

$h = (& ([scriptblock]::Create("@(" + (Get-Content -Raw -LiteralPath $Spec) + "`n`$null)")))[0]
if (-not ($h -is [hashtable])) { throw "not a declaration: $Spec" }
$changes = @()
if ($h.ContainsKey('changes')) { $changes = @($h.changes) } else { $changes = @(@{ file = $h.file; find = @($h.find); repl = @($h.repl) }) }
if ($changes.Count -eq 0) { throw "no changes declared in $Spec" }

$plan = @()
if ($Target -in @('headless','both')) {
    $plan += @{ t='spring-headless'; art=(Join-Path $bdir 'RelWithDebInfo\spring-headless.exe'); out='spring-broken-headless.exe' }
}
if ($Target -in @('spring','both')) {
    $plan += @{ t='spring';          art=(Join-Path $bdir 'RelWithDebInfo\spring.exe');          out='spring-broken.exe' }
}
if (-not (Test-Path -LiteralPath $engine)) { throw "engine source missing: $engine" }
if (-not (Test-Path -LiteralPath $bdir))   { throw "build tree missing: $bdir" }
if (-not (Test-Path -LiteralPath $CaseDir)) { New-Item -ItemType Directory -Force -Path $CaseDir | Out-Null }

# patch every file in memory first: a bad anchor fails before anything is written
$work = @()
foreach ($c in $changes) {
    $src = Join-Path $engine $c.file
    if (-not (Test-Path -LiteralPath $src)) { throw "source missing: $src" }
    # 30 Sep 2026 (the N05 builds): a change may name its anchor and replacement as FILES beside the declaration
    # (findFile / replFile, relative to the case's folder - a whole pristine file and its patched copy) instead of inline text
    $find = @(); $repl = @()
    if ($c.ContainsKey('findFile')) {
        foreach ($ff in @($c.findFile)) { $find += [IO.File]::ReadAllText((Join-Path $CaseDir $ff)) }
        foreach ($rf in @($c.replFile)) { $repl += [IO.File]::ReadAllText((Join-Path $CaseDir $rf)) }
    } else { $find = @($c.find); $repl = @($c.repl) }
    if ($find.Count -ne $repl.Count) { throw "Find/Repl count mismatch in $($c.file): $($find.Count) vs $($repl.Count)" }
    $txt = [IO.File]::ReadAllText($src)
    $patched = $txt
    for ($k = 0; $k -lt $find.Count; $k++) {
        $n = ([regex]::Matches($patched, [regex]::Escape($find[$k]))).Count
        if ($n -ne 1) { throw "anchor $($k + 1) of $($find.Count): count $n (must be 1) in $($c.file)" }
        $patched = $patched.Replace($find[$k], $repl[$k])
    }
    $work += @{ src = $src; patched = $patched; bak = (Join-Path $CaseDir (([IO.Path]::GetFileName($c.file)) + '.orig')); file = $c.file }
}
foreach ($w in $work) { Copy-Item -LiteralPath $w.src $w.bak -Force }
$script:restoreOk = $true
try {
    foreach ($w in $work) {
        [IO.File]::WriteAllText($w.src, $w.patched)
        (Get-Item -LiteralPath $w.src).LastWriteTime = Get-Date   # force MSBuild rebuild
    }
    foreach ($p in $plan) {
        $t0 = Get-Date
        $buildOut = @(& $cmake --build $bdir --config RelWithDebInfo --target $p.t -- /m /v:quiet 2>&1 | ForEach-Object { "$_" })
        $buildRc = $LASTEXITCODE
        # (1 Oct 2026: a linker's 'fatal error LNK' and MSBuild's own errors were hidden by ': error ' alone; 2 Oct 2026: the
        # whole output collected before filtering - 'Select-Object -First 20' stopped cmake before it set the exit code - and
        # the first errors carried in the exception, which case-run.ps1 prints when the script's own output is lost)
        $buildErr = @($buildOut | Where-Object { $_ -match ': (fatal )?error |LNK[0-9]{4}|MSB[0-9]{4}' })
        $buildErr | Select-Object -First 40 | ForEach-Object { Write-Host $_ }
        if ($buildRc -ne 0) { throw ("BUILD FAILED for target {0} (cmake exit {1}; {2} error line(s)): {3}" -f $p.t, $buildRc, $buildErr.Count, (($buildErr | Select-Object -First 5) -join ' || ')) }
        if (-not (Test-Path -LiteralPath $p.art)) { throw "artifact missing: $($p.art)" }
        if ((Get-Item -LiteralPath $p.art).LastWriteTime -lt $t0) { throw "artifact not rebuilt: $($p.art)" }
        $dest = Join-Path $CaseDir $p.out
        Copy-Item -LiteralPath $p.art $dest -Force
        $fs=[IO.File]::OpenRead($dest); $b1=$fs.ReadByte(); $b2=$fs.ReadByte(); $fs.Dispose()
        if ($b1 -ne 0x4d -or $b2 -ne 0x5a) { throw "harvested exe is not a PE: $dest" }
        Write-Host ("BUILT OK: {0} -> {1}  ({2:N1}s)" -f $p.t, $p.out, ((Get-Date)-$t0).TotalSeconds)
    }
} finally {
    # restore every file with retries (see build-one.ps1), then touch and verify the bytes
    foreach ($w in $work) {
        $restored = $false
        for ($i = 1; $i -le 30 -and -not $restored; $i++) {
            try { [IO.File]::WriteAllBytes($w.src, [IO.File]::ReadAllBytes($w.bak)); $restored = $true }
            catch { Start-Sleep -Milliseconds 700 }
        }
        (Get-Item -LiteralPath $w.src).LastWriteTime = Get-Date
        $ok = $restored -and ((Get-FileHash -LiteralPath $w.src -Algorithm SHA256).Hash -eq (Get-FileHash -LiteralPath $w.bak -Algorithm SHA256).Hash)
        if ($ok) { Write-Host ("RESTORED: {0} byte-identical to {1} (attempt {2})" -f $w.file, (Split-Path $w.bak -Leaf), ($i - 1)) }
        else { Write-Host ("RESTORE FAILED: {0} still differs from {1} - restore by hand before any later build" -f $w.src, $w.bak); $script:restoreOk = $false }
    }
}
if (-not $script:restoreOk) { throw "RESTORE FAILED: a source differs from its backup" }
