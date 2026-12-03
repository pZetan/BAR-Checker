# BAR-Checker: build the reading AI (ChkAI) from the engine's NullAI cmake target with the checker's AIExport.c (this
# folder) swapped in, and install it beside NullAI under runtime-install\AI\Skirmish\ChkAI\0.1 (its own AIInfo.lua names
# it 'ChkAI'). The NullAI source is restored afterwards; the engine's own NullAI stays as built. Run only when no engine
# build is in flight (the same build tree). 26 Sep 2026.
$proj = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$src = Join-Path $proj 'engine-src\AI\Skirmish\NullAI\src\AIExport.c'; $bak = "$src.chkbak"
$cmake = if ($env:CMAKE_EXE) { $env:CMAKE_EXE } else { 'cmake' }
"=== ChkAI build start $(Get-Date -Format 'HH:mm:ss')"
Copy-Item -LiteralPath $src -Destination $bak -Force
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'AIExport.c') -Destination $src -Force
try {
    & $cmake --build (Join-Path $proj 'engine-build') --config RelWithDebInfo --target NullAI -- /m /v:quiet 2>&1 | ForEach-Object { "$_" } | Select-Object -Last 12
    $code = $LASTEXITCODE
} finally {
    Copy-Item -LiteralPath $bak -Destination $src -Force; Remove-Item -LiteralPath $bak -Force
}
if ($code -ne 0) { "BUILD FAILED (cmake exit $code)"; exit 1 }
$dll = Get-ChildItem (Join-Path $proj 'engine-build\AI\Skirmish\NullAI') -Recurse -Filter 'SkirmishAI.dll' | Sort-Object LastWriteTime -Descending | Select-Object -First 1
if (-not $dll) { "no SkirmishAI.dll found under the build tree"; exit 1 }
"built: $($dll.FullName) ($($dll.LastWriteTime.ToString('HH:mm:ss')), $($dll.Length) bytes)"
$dst = Join-Path $proj 'runtime-install\AI\Skirmish\ChkAI\0.1'; New-Item -ItemType Directory -Force -Path $dst | Out-Null
Copy-Item -LiteralPath $dll.FullName -Destination (Join-Path $dst 'SkirmishAI.dll') -Force
$info = Get-Content -LiteralPath (Join-Path $proj 'runtime-install\AI\Skirmish\NullAI\0.1\AIInfo.lua')
$info = $info -replace "value  = 'NullAI'", "value  = 'ChkAI'" -replace "value  = 'Test AI using the new C interface'", "value  = 'BAR-Checker selection and group reader (NullAI plus three callback reads at fixed frames)'"
Set-Content -LiteralPath (Join-Path $dst 'AIInfo.lua') -Value $info
Copy-Item -LiteralPath (Join-Path $proj 'runtime-install\AI\Skirmish\NullAI\0.1\AIOptions.lua') -Destination (Join-Path $dst 'AIOptions.lua') -Force
"installed: $dst"; Get-ChildItem $dst | ForEach-Object { "  " + $_.Name + " " + $_.Length }
"=== ChkAI build end $(Get-Date -Format 'HH:mm:ss')"
exit 0
