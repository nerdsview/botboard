# BotBoard "This week" (12-25): what the Bot Board recorded in the last days, for the AI to write a short summary from.
#   week_v1.ps1 -Project "<folder>" [-Days 7]   (without -Days: the last 7 days, or the 7 before the newest note when that is older)
# It only collects what is written down: decisions, finished things, dropped ideas, lessons, catch-up notes, open jobs, what is
# waiting for the owner, follow-ups. It changes nothing but week_status.json (when the summary was last shown). ASCII-only; PowerShell 5.1.
param([string]$Project = (Get-Location).Path, [int]$Days = 7)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'nv_common.ps1')
$utf8 = New-Object Text.UTF8Encoding $false
try { [Console]::OutputEncoding = $utf8 } catch {}
$root = Find-NvProject $Project; if (-not $root) { Write-Output "No Bot Board in $Project."; exit 0 }
$bb = Join-Path $root 'BotBoard'
$now = Get-Date; $since = $now.Date.AddDays(-$Days)
function Lines([string]$n) { $f = Join-Path $bb $n; if (Test-Path -LiteralPath $f) { return [IO.File]::ReadAllLines($f, [Text.Encoding]::UTF8) } else { return @() } }
function DateIn([string]$s) { if ($s -match '(\d{4}-\d{2}-\d{2})') { try { return [datetime]::ParseExact($Matches[1], 'yyyy-MM-dd', $null) } catch {} }; return $null }
function Short([string]$s, [int]$n = 200) { $s = ($s -replace '\s+', ' ').Trim(); if ($s.Length -gt $n) { return $s.Substring(0, $n - 3) + '...' }; return $s }
$out = New-Object System.Text.StringBuilder
function Part([string]$title, $items, [int]$max = 25) {
  $items = @($items | Where-Object { $_ }); [void]$out.AppendLine("$title ($($items.Count))")
  foreach ($i in ($items | Select-Object -First $max)) { [void]$out.AppendLine("- $i") }
  if ($items.Count -gt $max) { [void]$out.AppendLine("- and $($items.Count - $max) more") }
}
# "## <date>..." entries of a page, and table rows that start with a date.
function Recent([string]$n) {
  $r = @()
  foreach ($l in (Lines $n)) {
    if ($l -match '\{[A-Za-z_ ]{3,}\}') { continue }
    if ($l -match '^## (.+)$' -or $l -match '^\|\s*(\d{4}-\d\d-\d\d.*)$') { $t = $Matches[1]; $d = DateIn $t; if ($d -and $d -ge $since -and $d -le $now) { $r += (Short ($t.TrimEnd('|', ' ') -replace '\s*\|\s*', ' | ')) } }
  }
  return $r
}
# Away for longer than that? Then the last week they did work on it, not an empty one (audit 12-29).
if (-not $PSBoundParameters.ContainsKey('Days')) { $d = DateIn ([string](@((Lines 'CATCH_UP.md') -match '^## (?!\{)') | Select-Object -First 1)); if ($d -and $d -lt $since) { $since = $d.AddDays(-7) } }
[void]$out.AppendLine("From $($since.ToString('yyyy-MM-dd')) to $($now.ToString('yyyy-MM-dd')), as written on the Bot Board of $(Split-Path $root -Leaf):")
Part 'FINISHED (MADE.md)' (Recent 'MADE.md')
Part 'DECIDED (DECISIONS.md)' (Recent 'DECISIONS.md')
Part 'DROPPED (RULED_OUT.md)' (Recent 'RULED_OUT.md')
Part 'LEARNED (LESSONS.md)' (Recent 'LESSONS.md')

# Catch-up notes: what was done and what was left open.
$notes = @(); $keep = $false
foreach ($l in (Lines 'CATCH_UP.md')) {
  if ($l -match '^## (.+)$') { $h = $Matches[1]; $d = DateIn $h; $keep = ($h -notmatch '^\{' -and $d -and $d -ge $since -and $d -le $now); if ($keep) { $notes += (Short $h 80) }; continue }
  if ($keep -and $notes.Count -and $l -match '^\s*-\s*\*\*(Done|Open|Not checked):\*\*\s*(.+)$') { $notes[-1] += " / $($Matches[1]): $(Short $Matches[2] 160)" }
}
Part 'NOTES BETWEEN CHATS (CATCH_UP.md, newest first)' $notes 12

# Stages of the plan that aren't done.
$st = @(); $in = $false
foreach ($l in (Lines 'PLAN.md')) {
  if ($l -match '^## ') { $in = ($l -match '^## Stages'); continue }
  if ($in -and $l -notmatch '\{' -and $l -match '^\|\s*\d+\s*\|\s*([^|]+?)\s*\|[^|]*\|\s*([^|]*?)\s*\|' -and $Matches[2] -notmatch '(?i)^\W*(done|dropped)') { $st += "$(Short $Matches[1] 120): $($Matches[2])" }
}
Part 'STAGES NOT DONE YET (PLAN.md)' $st 12

# Jobs with parts not ticked yet.
$jobs = @(); $j = $null; $todo = 0; $done = 0
foreach ($l in (@(Lines 'PLAN.md') + '### Job: ')) {
  if ($l -match '^### Job: (.*)$') { if ($j -and $todo) { $jobs += "$(Short $j 90): $done of $($done + $todo) parts done" }; $j = $Matches[1]; $todo = 0; $done = 0; continue }
  if ($l -match '^\s*[-*]\s*\[ \]') { $todo++ } elseif ($l -match '^\s*[-*]\s*\[[xX]\]') { $done++ }
}
Part 'JOBS STILL OPEN (PLAN.md)' $jobs
Part 'WAITING FOR THE OWNER (WAITING.md)' @(Get-WaitingList $bb | ForEach-Object { "$($_.What)$(if ($_.Suggest) { " (suggested: $($_.Suggest))" }), since $($_.Since)" })
$soon = @(); $late = @()
foreach ($l in (Lines 'FOLLOW_UPS.md')) {
  if ($l -match '^\|\s*(\d{4}-\d{2}-\d{2})\s*\|\s*([^|]+?)\s*\|\s*[^|]*\|\s*([^|]*?)\s*\|' -and $Matches[3] -notmatch '(?i)done|dropped') {
    $d = DateIn $Matches[1]; if ($d -lt $now.Date) { $late += "$($Matches[1]): $($Matches[2])" } elseif ($d -le $now.Date.AddDays(7)) { $soon += "$($Matches[1]): $($Matches[2])" }
  }
}
Part 'OVERDUE FOLLOW-UPS' $late
Part 'DUE IN THE NEXT 7 DAYS' $soon
$nc = @(Get-ChildItem -LiteralPath (Join-Path $bb 'saved_chats') -Filter *.jsonl -ErrorAction SilentlyContinue | Where-Object { $_.LastWriteTime -ge $since }).Count
[void]$out.AppendLine("Chats saved in this time: $nc")
Write-Output $out.ToString()
try {
  $wf = Join-Path $bb 'week_status.json'; $of = $null
  if (Test-Path -LiteralPath $wf) { try { $of = (Get-Content -LiteralPath $wf -Raw -Encoding UTF8 | ConvertFrom-Json).offered } catch {} }
  [IO.File]::WriteAllText($wf, ([ordered]@{ offered = $of; shown = (Get-Date -Format 's') } | ConvertTo-Json), $utf8)
} catch {}
exit 0
