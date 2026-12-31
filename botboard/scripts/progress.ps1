# BotBoard progress outline (D38): after every finished task, a short "where we are" from PLAN.md.
#   progress.ps1 -Project "<folder>"
# Reads the Stages table (State column) and the newest job's chunk list ("- [x] 1. name (time)" / "- [ ] ...").
# Prints at most about 8 lines plus a link to the plan. ASCII-only source; PowerShell 5.1.
param([string]$Project = (Get-Location).Path)
$ErrorActionPreference = 'Stop'
try { $Project = (Resolve-Path -LiteralPath $Project).Path } catch {}
$plan = Join-Path $Project 'BotBoard\PLAN.md'
if (-not (Test-Path -LiteralPath $plan)) { Write-Output 'No plan yet (BotBoard\PLAN.md).'; exit 0 }
$lines = [IO.File]::ReadAllLines($plan, [Text.Encoding]::UTF8)
[Console]::OutputEncoding = [Text.Encoding]::UTF8   # the marks below are not ASCII
$DONE = [string][char]0x2713; $NEXT = [string][char]0x2192; $LEFT = [string][char]0x25CB

# Stages
$sDone = @(); $sNow = @(); $sLeft = @()
$inStages = $false
foreach ($l in $lines) {
  if ($l -match '^## Stages') { $inStages = $true; continue }
  if ($inStages -and $l -match '^## ') { break }
  if ($inStages -and $l -match '^\|\s*\d+\s*\|') {
    $c = @($l.Trim().Trim('|') -split '\|' | ForEach-Object { $_.Trim() })
    if ($c.Count -lt 4 -or $c[1] -match '^\{') { continue }
    $state = $c[-1].ToLowerInvariant()
    if ($state -match 'done|finished') { $sDone += $c[1] } elseif ($state -match 'doing|now|in progress') { $sNow += $c[1] } else { $sLeft += $c[1] }
  }
}

# Newest job and its chunks
$jobAt = -1; for ($i = 0; $i -lt $lines.Length; $i++) { if ($lines[$i] -match '^### Job: ') { $jobAt = $i } }
$jName = ''; $cDone = @(); $cLeft = @(); $ticked = $false
if ($jobAt -ge 0) {
  $jName = $lines[$jobAt] -replace '^### Job:\s*', ''
  for ($i = $jobAt + 1; $i -lt $lines.Length; $i++) {
    if ($lines[$i] -match '^#{2,3} ') { break }
    if ($lines[$i] -match '^\s*Tick list:') { $ticked = $true }
    if ($lines[$i] -match '^\s*[-*]\s*\[(x|X| )\]\s*(.+)$') { if ($Matches[1] -ne ' ') { $cDone += $Matches[2].Trim() } else { $cLeft += $Matches[2].Trim() } }
  }
}

$name = Split-Path $Project -Leaf
$out = New-Object System.Collections.Generic.List[string]
$out.Add("**Where we are: $name**")
if ($jName -and -not ($cDone.Count + $cLeft.Count)) {
  # A small job that wasn't split into parts (walkthrough 12-20: it printed "0 of 0 parts done").
  $out.Add("**Job:** $jName (one piece)")
  $out.Add($(if ($ticked) { "$DONE Done: finished and checked" } else { "$NEXT Next: finish it, then its tick list" }))
} elseif ($jName) {
  $out.Add("**Job:** $jName ($($cDone.Count) of $($cDone.Count + $cLeft.Count) parts done)")
  if ($cDone.Count) { $out.Add("$DONE Done: " + (($cDone | Select-Object -Last 2) -join '; ') + $(if ($cDone.Count -gt 2) { " (+$($cDone.Count - 2) earlier)" } else { '' })) }
  if ($cLeft.Count) { $out.Add("$NEXT Next: " + $cLeft[0]) }
  if ($cLeft.Count -gt 1) { $out.Add("$LEFT Left: " + (($cLeft | Select-Object -Skip 1) -join '; ')) }
  if (-not $cLeft.Count -and $cDone.Count) { $out.Add($(if ($ticked) { "$DONE Job finished and checked" } else { "$NEXT Next: job finished; tick list and scores" })) }
}
# Earlier jobs with parts still open (audit 12-29: a finished newest card hid two of them).
$open = @(); $on = ''; $ol = 0
for ($i = 0; $i -lt $jobAt; $i++) {
  if ($lines[$i] -match '^### Job:\s*(.+)$') { if ($ol) { $open += "$on ($ol left)" }; $on = $Matches[1].Trim(); $ol = 0 }
  elseif ($on -and $lines[$i] -match '^\s*[-*]\s*\[ \]\s*\S') { $ol++ }
}
if ($ol) { $open += "$on ($ol left)" }
if ($open.Count) { $out.Add("$LEFT Also open: " + (($open | Select-Object -Last 3) -join '; ') + $(if ($open.Count -gt 3) { " (+$($open.Count - 3) earlier)" } else { '' })) }
if ($sDone.Count -or $sNow.Count -or $sLeft.Count) {
  $out.Add("**Stages:** $($sDone.Count) done" + $(if ($sNow.Count) { ", now: $($sNow -join ', ')" } else { '' }) + $(if ($sLeft.Count) { ", then: " + ($sLeft -join ', ') } else { '' }))
}
$out.Add("Full plan: [PLAN.md](<$plan>)")
$out | ForEach-Object { Write-Output $_ }
exit 0
