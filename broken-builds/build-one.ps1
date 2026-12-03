# build-one.ps1 - patch ONE engine source file, build the requested target, harvest the
# exe into the broken-build case dir, restore the source. Mechanics (backup -> patch ->
# touch -> build -> harvest -> restore -> touch), scoped to one broken build.
#
# Builds from THIS project only: <repo>\engine-src + engine-build.
#
# Usage:
#   build-one.ps1 -CaseDir <broken-builds\NAME> -File <rts\...\X.cpp> -Find <s> -Repl <s>
#   17 Sep 2026: -Find and -Repl take arrays of equal length, applied in order (each anchor must
#   occur exactly once in the text as patched so far); a single string is a one-element array.
#   build-one.ps1 ... -Target spring            # gui binary, for gui-only collectors
#   build-one.ps1 ... -Target both              # headless + gui in one pass
#
# -Target headless (default) harvests spring-broken-headless.exe
# -Target spring            harvests spring-broken.exe
# -Target both              harvests both
param(
    [Parameter(Mandatory)] [string] $CaseDir,
    [Parameter(Mandatory)] [string] $File,
    [Parameter(Mandatory)] [string[]] $Find,
    [Parameter(Mandatory)] [string[]] $Repl,
    [ValidateSet('headless','spring','both')] [string] $Target = 'headless'
)
$ErrorActionPreference = 'Stop'
$proj   = Split-Path -Parent $PSScriptRoot          # the repo root
$engine = Join-Path $proj 'engine-src'
$bdir   = Join-Path $proj 'engine-build'
$cmake  = if ($env:CMAKE_EXE) { $env:CMAKE_EXE } else { 'cmake' }    # cmake on the PATH, or set CMAKE_EXE
$src    = Join-Path $engine $File

# target -> (cmake target, built artifact, harvested name)
$plan = @()
if ($Target -in @('headless','both')) {
    $plan += @{ t='spring-headless'; art=(Join-Path $bdir 'RelWithDebInfo\spring-headless.exe'); out='spring-broken-headless.exe' }
}
if ($Target -in @('spring','both')) {
    $plan += @{ t='spring';          art=(Join-Path $bdir 'RelWithDebInfo\spring.exe');          out='spring-broken.exe' }
}

if (-not (Test-Path -LiteralPath $engine)) { throw "engine source missing: $engine" }
if (-not (Test-Path -LiteralPath $bdir))   { throw "build tree missing: $bdir" }
if (-not (Test-Path -LiteralPath $src))    { throw "source missing: $src" }
if (-not (Test-Path -LiteralPath $CaseDir)) { New-Item -ItemType Directory -Force -Path $CaseDir | Out-Null }

$txt = [IO.File]::ReadAllText($src)
if ($Find.Count -ne $Repl.Count) { throw "Find/Repl count mismatch: $($Find.Count) vs $($Repl.Count)" }
$patched = $txt
for ($k = 0; $k -lt $Find.Count; $k++) {
    $n = ([regex]::Matches($patched, [regex]::Escape($Find[$k]))).Count
    if ($n -ne 1) { throw "anchor $($k + 1) of $($Find.Count): count $n (must be 1) in $File" }
    $patched = $patched.Replace($Find[$k], $Repl[$k])
}

$bak = Join-Path $CaseDir (([IO.Path]::GetFileName($File)) + '.orig')
Copy-Item -LiteralPath $src $bak -Force
try {
    [IO.File]::WriteAllText($src, $patched)
    (Get-Item -LiteralPath $src).LastWriteTime = Get-Date   # force MSBuild rebuild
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
        # PE sanity
        $fs=[IO.File]::OpenRead($dest); $b1=$fs.ReadByte(); $b2=$fs.ReadByte(); $fs.Dispose()
        if ($b1 -ne 0x4d -or $b2 -ne 0x5a) { throw "harvested exe is not a PE: $dest" }
        Write-Host ("BUILT OK: {0} -> {1}  ({2:N1}s)" -f $p.t, $p.out, ((Get-Date)-$t0).TotalSeconds)
    }
} finally {
    # Restore with retries: Windows refuses the write while another process still holds the
    # just-compiled file memory-mapped ("user-mapped section open"), which left the source
    # patched five times in one day (2-3 Sep 2026). Then touch, so the next build recompiles
    # from the restored text (a plain copy kept the backup's old timestamp, hiding the change
    # from the build system), and verify the bytes.
    $restored = $false
    for ($i = 1; $i -le 30 -and -not $restored; $i++) {
        try { [IO.File]::WriteAllBytes($src, [IO.File]::ReadAllBytes($bak)); $restored = $true }
        catch { Start-Sleep -Milliseconds 700 }
    }
    (Get-Item -LiteralPath $src).LastWriteTime = Get-Date   # next build recompiles clean
    $script:restoreOk = $restored -and ((Get-FileHash -LiteralPath $src -Algorithm SHA256).Hash -eq (Get-FileHash -LiteralPath $bak -Algorithm SHA256).Hash)
    if ($script:restoreOk) { Write-Host ("RESTORED: {0} byte-identical to {1} (attempt {2})" -f $File, (Split-Path $bak -Leaf), ($i - 1)) }
    else { Write-Host ("RESTORE FAILED: {0} still differs from {1} - restore by hand before any later build" -f $src, $bak) }
}
if (-not $script:restoreOk) { throw "RESTORE FAILED: $src differs from $bak" }
