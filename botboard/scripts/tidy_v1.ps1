# BotBoard monthly check (chunk 11): what's stale, what's grown too big, what the Bot Board did this month.
#   tidy_v1.ps1 -Project "<folder>"            run the check now; writes BotBoard\TIDY_REPORT.md and tidy_status.json
# The start step runs it in the background when the last check is 30+ days old. It only reports: it never
# deletes, moves or edits project files. Every flag can be counted by the owner. ASCII-only; PowerShell 5.1.
param([string]$Project = (Get-Location).Path)
$ErrorActionPreference = 'Stop'
$bb = Join-Path $Project 'BotBoard'
$statusFile = Join-Path $bb 'tidy_status.json'
$utf8 = New-Object Text.UTF8Encoding $false
$now = Get-Date
function Words([string]$f) { if (Test-Path -LiteralPath $f) { return (([IO.File]::ReadAllText($f, [Text.Encoding]::UTF8)) -split '\s+' | Where-Object { $_ }).Count } else { return 0 } }
function Lines([string]$f) { if (Test-Path -LiteralPath $f) { return [IO.File]::ReadAllLines($f, [Text.Encoding]::UTF8) } else { return @() } }
function DateIn([string]$s) { if ($s -match '(\d{4}-\d{2}-\d{2})') { try { return [datetime]::ParseExact($Matches[1], 'yyyy-MM-dd', $null) } catch {} }; return $null }

try {
  $flags = New-Object System.Collections.Generic.List[string]

  # 1. Unconfirmed items older than 14 days (DECISIONS, LESSONS): confirm or drop.
  foreach ($fn in @('DECISIONS.md', 'LESSONS.md')) {
    $head = $null; $hd = $null; $body = ''
    $ls = @(Lines (Join-Path $bb $fn)) + @('## <end>')
    foreach ($l in $ls) {
      if ($l -match '^## ') {
        if ($head -and $hd -and $body -match '(?i)\bunconfirmed\b' -and ($now - $hd).TotalDays -gt 14) { $flags.Add("Unconfirmed for $([int]($now - $hd).TotalDays) days in ${fn}: '$($head -replace '^##\s*', '')'. Confirm or drop?") }
        $head = $l; $hd = DateIn $l; $body = ''
      } else { $body += $l + "`n" }
    }
  }

  # 2. Follow-ups more than 14 days overdue and still open.
  foreach ($l in (Lines (Join-Path $bb 'FOLLOW_UPS.md'))) {
    if ($l -match '^\|\s*(\d{4}-\d{2}-\d{2})\s*\|\s*([^|]+?)\s*\|\s*[^|]*\|\s*([^|]*?)\s*\|') {
      $d = DateIn $Matches[1]
      if ($d -and ($now - $d).TotalDays -gt 14 -and $Matches[3] -notmatch '(?i)done|dropped') { $flags.Add("Follow-up $([int]($now - $d).TotalDays) days overdue: '$($Matches[2])'. Do it, re-date it, or drop it?") }
    }
  }

  # 3. Later items parked more than 60 days.
  $inLater = $false
  foreach ($l in (Lines (Join-Path $bb 'PLAN.md'))) {
    if ($l -match '^## ') { $inLater = ($l -match '^## Later'); continue }
    if ($inLater -and $l -match '^\s*[-*]\s+(.+)$') { $d = DateIn $l; if ($d -and ($now - $d).TotalDays -gt 60) { $flags.Add("Parked in Later for $([int]($now - $d).TotalDays) days: '$($Matches[1].Trim())'. Plan it, keep it, or rule it out?") } }
  }

  # 4. A stage marked doing while the plan hasn't changed in 30 days.
  $pf = Join-Path $bb 'PLAN.md'
  if (Test-Path -LiteralPath $pf) {
    $age = ($now - (Get-Item -LiteralPath $pf).LastWriteTime).TotalDays
    if ($age -gt 30) { foreach ($l in (Lines $pf)) { if ($l -match '^\|\s*\d+\s*\|\s*([^|]+?)\s*\|[^|]*\|\s*doing\s*\|') { $flags.Add("Stage '$($Matches[1])' is marked doing, but the plan hasn't changed in $([int]$age) days. Still going?") } } }
  }

  # 5. Catch-up notes past 30: offer to retire the older ones.
  $nNotes = @((Lines (Join-Path $bb 'CATCH_UP.md')) | Where-Object { $_ -match '^## (?!\{)' }).Count
  if ($nNotes -gt 30) { $flags.Add("$nNotes catch-up notes; chats read only the newest. Retire all but the newest 10 to archive\ (kept, searchable)?") }

  # 6. Kept copies older than 90 days.
  $cd = Join-Path $bb 'copies'
  $old = @(Get-ChildItem -LiteralPath $cd -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '^\d{8}$' -and ($now - [datetime]::ParseExact($_.Name, 'yyyyMMdd', $null)).TotalDays -gt 90 })
  if ($old.Count) {
    $mb = [math]::Round((($old | ForEach-Object { Get-ChildItem -LiteralPath $_.FullName -Recurse -File } | Measure-Object Length -Sum).Sum) / 1MB, 1)
    $flags.Add("$($old.Count) days of kept copies are over 90 days old ($mb MB). Clear them? They are the only old versions of those files: backups hold the project as it was on that day, not these copies.")
  }
  # 6b. Kept copies over 500 MB in all (D40).
  $allMb = [math]::Round(((Get-ChildItem -LiteralPath $cd -Recurse -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum) / 1MB, 1)
  if ($allMb -gt 500) { $flags.Add("Kept copies take $allMb MB. Clear the oldest? Backups don't hold these copies, so cleared ones are gone for good.") }

  # 7. Pages grown past their caps.
  $sw = Words (Join-Path $bb 'START_PAGE.md'); if ($sw -gt 1050) { $flags.Add("The start page is $sw words (cap 1,050); every chat pays for it. Move detail into a read-when file?") }
  $nvHome = if ($env:NERDSVIEW_HOME) { $env:NERDSVIEW_HOME } else { Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'BotBoard' }
  $aw = Words (Join-Path $nvHome 'About you.md'); if ($aw -gt 400) { $flags.Add("About you is $aw words (cap 400; every chat is handed it at its start). Merge or trim?") }

  # 8. The Bot Board's own upkeep.
  $bs = Join-Path $bb 'backup_status.json'
  if (Test-Path -LiteralPath $bs) {
    $b = Get-Content -LiteralPath $bs -Raw -Encoding UTF8 | ConvertFrom-Json; $bage = ($now - [datetime]$b.when).TotalDays
    if (-not $b.ok) { $flags.Add("UPKEEP: the last backup failed ($($b.message)).") } elseif ($bage -gt 7) { $flags.Add("UPKEEP: no backup for $([int]$bage) days.") }
    if ($b.ok -and $b.big) { $flags.Add("Backups are getting big: $($b.big). Keep fewer, or keep them on another drive?") }
  } else { $flags.Add('UPKEEP: no backup has run yet.') }
  $gl = @(Lines (Join-Path $bb 'guard_log.txt') | Where-Object { $_ -match '^(\d{4}-\d{2}-\d{2}) .*guard error' -and ($now - (DateIn $_)).TotalDays -le 30 })
  if ($gl.Count) { $flags.Add("UPKEEP: the safety step hit $($gl.Count) error(s) this month (guard_log.txt).") }

  # The month in numbers (D36: plain facts, no praise).
  $since = $now.AddDays(-30)
  $nChats = @(Get-ChildItem -LiteralPath (Join-Path $bb 'saved_chats') -Filter *.jsonl -ErrorAction SilentlyContinue | Where-Object { $_.LastWriteTime -ge $since }).Count
  $gAll = @(Lines (Join-Path $bb 'guard_log.txt') | Where-Object { $d = DateIn $_; $d -and $d -ge $since.Date })
  $nAsked = @($gAll | Where-Object { $_ -match ' asked: | handed back once: ' }).Count
  $nCopies = @($gAll | Where-Object { $_ -match '^\S+ \S+ copy kept: ' }).Count
  $nDec = @((Lines (Join-Path $bb 'DECISIONS.md')) | Where-Object { $_ -match '^## ' -and ($d = DateIn $_) -and $d -ge $since.Date }).Count
  $nLes = @((Lines (Join-Path $bb 'LESSONS.md')) | Where-Object { $_ -match '^## ' -and ($d = DateIn $_) -and $d -ge $since.Date }).Count
  $month = "Last 30 days: $nChats chats saved, $nCopies copies kept before changes, $nAsked risky steps stopped for a second look, $nDec decisions and $nLes lessons recorded."

  $r = New-Object System.Text.StringBuilder
  [void]$r.AppendLine("# Monthly check, $($now.ToString('yyyy-MM-dd h:mm tt'))"); [void]$r.AppendLine('')
  [void]$r.AppendLine($month); [void]$r.AppendLine('')
  if ($flags.Count) { [void]$r.AppendLine("## $($flags.Count) thing(s) to look at"); [void]$r.AppendLine(''); foreach ($f in $flags) { [void]$r.AppendLine("- $f") } }
  else { [void]$r.AppendLine('Nothing to look at.') }
  [void]$r.AppendLine(''); [void]$r.AppendLine('Nothing was changed by this check. Retiring keeps the item and its reason in archive\.')
  [IO.File]::WriteAllText((Join-Path $bb 'TIDY_REPORT.md'), $r.ToString(), $utf8)
  $st = [ordered]@{ when = $now.ToString('s'); ok = $true; flags = $flags.Count; message = $month }
  [IO.File]::WriteAllText($statusFile, ($st | ConvertTo-Json), $utf8)
  Write-Output "Monthly check: $($flags.Count) flag(s). $month"
} catch {
  $st = [ordered]@{ when = $now.ToString('s'); ok = $false; flags = 0; message = $_.Exception.Message }
  try { [IO.File]::WriteAllText($statusFile, ($st | ConvertTo-Json), $utf8) } catch {}
  Write-Output "Monthly check failed: $($_.Exception.Message)"
}
exit 0
