# next-check.ps1 - print the next coverage idea from coverage-ideas.json that is not yet
# proven in coverage-mapping-vetted.csv.
#
#   pwsh -NoProfile -File broken-builds\next-check.ps1
#   pwsh -NoProfile -File ...\next-check.ps1 -List      # the whole remaining queue
#
# An idea is DONE when a vetted row's `Coverage Obligation` starts with the idea's id
# (e.g. "N2-016 Drag-box selection resolves the same unit set"). Nothing else about the
# row is matched, so its wording can be edited without re-opening the item.
param([switch] $List)
$ErrorActionPreference = 'Stop'
$proj   = Split-Path -Parent $PSScriptRoot
$ideas  = Join-Path $proj 'coverage-ideas.json'
$vetted = Join-Path $proj 'coverage-mapping-vetted.csv'

$all = (Get-Content -LiteralPath $ideas -Raw -Encoding UTF8 | ConvertFrom-Json).coverage_ideas
$done = @{}
if (Test-Path -LiteralPath $vetted) {
    foreach ($v in Import-Csv -LiteralPath $vetted) {
        if ($v.'Coverage Obligation' -match '^([A-Z]\d-\d{3})\b') { $done[$Matches[1]] = $true }
    }
}
$queue = @($all | Where-Object { -not $done[$_.id] })

Write-Host ("QUEUE: {0} of {1} coverage ideas still unproven ({2} proven)" -f
            $queue.Count, $all.Count, $done.Count)
if ($queue.Count -eq 0) { Write-Host 'Nothing left.'; return }

$show = if ($List) { $queue } else { $queue[0] }
foreach ($q in $show) {
    Write-Host ''
    Write-Host ('  Id                  : {0}' -f $q.id)                                    # the vetted row's Coverage Obligation starts with this
    Write-Host ('  Title               : {0}' -f $q.title)
    Write-Host ('  Broken behaviour    : {0}' -f $q.broken_engine_behaviour)
    Write-Host ('  How to expose it    : {0}' -f $q.how_it_could_expose_the_change)
    Write-Host ('  Raw result differing: {0}' -f $q.raw_external_result_that_could_differ)
    Write-Host ('  Why correct is safe : {0}' -f $q.why_correct_optimizations_would_not_trip_it)
    Write-Host ('  Prior occurrence    : {0} {1}' -f $q.prior_occurrence.status, $q.prior_occurrence.summary)
    Write-Host ('  Engine refs         : {0}' -f (($q.engine_refs | ForEach-Object { '{0}:{1}' -f $_.file, $_.line }) -join ', '))
    Write-Host ('  Evidence entries    : {0}' -f @($q.evidence).Count)
    foreach ($u in $q.unknowns) { Write-Host ('  Unknown             : {0}' -f $u) }
}
