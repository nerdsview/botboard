# NerdsView shared helpers (dot-source this file). PowerShell 5.1 only.

function Get-NvHome {
  if ($env:NERDSVIEW_HOME) { return $env:NERDSVIEW_HOME }
  return (Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'BotBoard')
}

# Pages may be open in another program (Word lets others read, not write): read them anyway. Throws only if it can't.
function Read-NvText([string]$f) {
  $s = New-Object IO.FileStream($f, [IO.FileMode]::Open, [IO.FileAccess]::Read, ([IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete))
  try { return (New-Object IO.StreamReader($s, [Text.Encoding]::UTF8)).ReadToEnd() } finally { $s.Dispose() }
}
function Read-NvLines([string]$f) {
  $t = (Read-NvText $f).Replace("`r`n", "`n").Replace("`r", "`n"); if ($t.EndsWith("`n")) { $t = $t.Substring(0, $t.Length - 1) }
  return ,([string[]]$t.Split("`n"))
}
# Which service copies this folder to the internet, going by its path. '' = none that shows.
function Get-SyncName([string]$path) {
  if ($path -match '(?i)\\OneDrive') { return 'OneDrive' }; if ($path -match '(?i)\\Dropbox') { return 'Dropbox' }
  if ($path -match '(?i)\\(iCloudDrive|iCloud)') { return 'iCloud' }; if ($path -match '(?i)\\(Google Drive|My Drive)') { return 'Google Drive' }
  return ''
}

# The project folder a chat belongs to: the nearest folder, going up, that holds BotBoard\START_PAGE.md. A chat's
# working folder moves when it changes folder, so looking only there switched every step off in a subfolder
# (audit 12-21). The folder the chat was opened in goes first, then the folder it is in now. $null = no Bot Board.
function Find-NvProject([string]$from) {
  foreach ($start in @($env:CLAUDE_PROJECT_DIR, $from)) {
    if (-not $start) { continue }
    try { $d = [IO.Path]::GetFullPath($start.Replace('/', '\')) } catch { continue }
    while ($d) {
      if ([IO.File]::Exists([IO.Path]::Combine($d, 'BotBoard\START_PAGE.md'))) { if ($d.Length -gt 3) { $d = $d.TrimEnd('\') }; return $d }
      $d = [IO.Path]::GetDirectoryName($d)
    }
  }
  return $null
}

# Backups (daily since 12-25). Due = none yet, the last good one is from an earlier day ("backup_every_days" in
# nerdsview_settings.json: another number of days), or a failed one is over 19 hours old. Not while one is running.
function Get-BackupEvery([string]$base) {
  $cf = Join-Path $base 'nerdsview_settings.json'
  if ([IO.File]::Exists($cf)) { try { $n = [int]((Read-NvText $cf | ConvertFrom-Json).backup_every_days); if ($n -ge 1) { return $n } } catch {} }
  return 1
}
# Is a backup of this project running? Its note names the process, so one left by a power cut doesn't block for hours.
function Test-NvLock([string]$base) {
  $lock = Join-Path $base 'backup_running.txt'
  if (-not [IO.File]::Exists($lock)) { return $false }
  $h = ((Get-Date) - [IO.File]::GetLastWriteTime($lock)).TotalHours; $t = ''
  try { $t = Read-NvText $lock } catch {}
  if ($t -match '\|(\d+)\s*$') { $pr = Get-Process -Id ([int]$Matches[1]) -ErrorAction SilentlyContinue; return [bool]($pr -and $pr.ProcessName -match '(?i)^(powershell|pwsh)' -and $h -lt 24) }
  return ($h -lt 6)
}
function Test-BackupDue([string]$base) {
  try {
    if (Test-NvLock $base) { return $false }
    $sf = Join-Path $base 'backup_status.json'
    if (-not [IO.File]::Exists($sf)) { return $true }
    $b = (Read-NvText $sf) | ConvertFrom-Json
    if (-not $b.ok) { return (((Get-Date) - [datetime]$b.when).TotalDays -ge 0.8) }
    return ((Get-Date).Date -ge ([datetime]$b.when).Date.AddDays((Get-BackupEvery $base)))
  } catch { return $true }
}
# Runs the backup in the background: it never holds up a chat. $why is written in the backup's status.
function Start-NvBackup([string]$proj, [string]$why = '', [switch]$BeforeCondense) {
  $a = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$(Join-Path $PSScriptRoot 'backup_v1.ps1')`"", '-Project', "`"$proj`"")
  if ($why) { $a += @('-Why', "`"$why`"") }
  # Big projects on a slower plan ("backup_every_days" above 1): before condensing, only when one is due anyway.
  if ($BeforeCondense -and (Get-BackupEvery (Join-Path $proj 'BotBoard')) -le 1) { $a += @('-Force', '-MinGapMinutes', '30') }
  Start-Process -FilePath 'powershell' -WindowStyle Hidden -ArgumentList $a
}

# Rows of the first table under a "## <heading>" of a page, without the template's own {rows}.
function Get-TableRows([string]$file, [string]$headingRx) {
  $out = New-Object System.Collections.Generic.List[object]
  if (-not (Test-Path -LiteralPath $file)) { return ,$out }
  $in = $false; $hdr = $false
  foreach ($l in (Read-NvLines $file)) {
    if ($l -match '^#{1,3} ') { $in = ($l -match $headingRx); $hdr = $false; continue }
    if (-not $in -or $l -notmatch '^\s*\|') { continue }
    if ($l -match '^\s*\|[\s:|-]+\|?\s*$') { continue }
    if (-not $hdr) { $hdr = $true; continue }
    if ($l -match '\{[^}]*\}') { continue }
    $out.Add([string[]]@($l.Trim().Trim('|') -split '\|' | ForEach-Object { $_.Trim() }))
  }
  return ,$out
}
# The outside sources this project uses (SOURCES.md): one line each. Columns: source, where, use it for, trust, added.
function Get-SourceList([string]$base) {
  $use = @(); $not = @()
  foreach ($r in (Get-TableRows (Join-Path $base 'SOURCES.md') '^## Outside sources')) {
    if ($r.Count -lt 4 -or -not $r[0]) { continue }
    if ($r[3] -match "(?i)^\W*(don.?t|do not|not|never|avoid)\b") { $not += $r[0]; continue }
    $use += [pscustomobject]@{ Name = $r[0]; Trusted = ($r[3] -match '(?i)^\W*trusted'); Line = "- $($r[0])$(if ($r[1]) { " ($($r[1]))" })$(if ($r[2]) { ": $($r[2])" })$(if ($r[3] -notmatch '(?i)^\W*trusted') { ' [suggested, not confirmed]' })" }
  }
  return [pscustomobject]@{ Use = @(@($use | Where-Object { $_.Trusted }) + @($use | Where-Object { -not $_.Trusted })); Not = $not }
}
# What the chats are waiting on the owner for (WAITING.md): open rows only. Columns: since, what, suggested answer, for, state.
function Get-WaitingList([string]$base) {
  $out = @()
  foreach ($r in (Get-TableRows (Join-Path $base 'WAITING.md') '^# ')) {
    if ($r.Count -lt 3 -or -not $r[1]) { continue }
    if ($r.Count -ge 5 -and $r[4] -match '(?i)^\W*(answered|done|dropped|closed)\b') { continue }
    $out += [pscustomobject]@{ Since = $r[0]; What = $r[1]; Suggest = $r[2] }
  }
  return $out   # callers wrap it in @(): a leading comma here once made every board show one waiting row
}

# Where the start step leaves a new chat's first line for the before-message step, which hands it over beside the owner's
# first message (audit item 12: from the start note alone, 2 of 11 test chats opened with it). $null = no usable id.
function Get-FirstLineFile([string]$session) {
  $id = $session -replace '[^A-Za-z0-9-]', ''
  if (-not $id) { return $null }
  return (Join-Path ([IO.Path]::GetTempPath()) "botboard_first_$id.txt")
}

# The project's tag list: the "**Tags:** a, b, c." line on the start page.
function Get-TagList([string]$base) {
  $sp = Join-Path $base 'START_PAGE.md'
  if (-not (Test-Path -LiteralPath $sp)) { return @() }
  foreach ($l in (Read-NvLines $sp)) {
    if ($l -match '^\*\*Tags:\*\*\s*(.+)$') {
      $s = $Matches[1]
      $cut = $s.IndexOf('. '); if ($cut -ge 0) { $s = $s.Substring(0, $cut) }
      return @($s.TrimEnd('.') -split ',' | ForEach-Object { $_.Trim().ToLowerInvariant() } | Where-Object { $_ -and $_ -notmatch '[{}]' })
    }
  }
  return @()
}

# The owner's rules: what stands under "## Always" in PLAN.md, without the template's own words.
function Get-RuleList([string]$plan) {
  $out = @(); $in = $false
  if (-not (Test-Path -LiteralPath $plan)) { return ,$out }
  foreach ($l in (Read-NvLines $plan)) {
    if ($l -match '^## ') { $in = ($l -match '^## Always'); continue }
    if (-not $in -or $l -match '\{[^}]*\}') { continue }
    $t = ($l -replace '^\s*Every job follows these\.\s*', '' -replace "^\s*The owner's rules, in their words\..*$", '').Trim()
    if ($t -and $t -ne '---') { if ($t -notmatch '^[-*|]') { $t = "- $t" }; $out += $t }
  }
  return ,$out
}

# Lessons, one line each, oldest first. Chats write them as "## <date>: <lesson>" or as rows of a table.
function Get-LessonList([string]$file) {
  $out = @(); $col = 1
  if (-not (Test-Path -LiteralPath $file)) { return $out }
  foreach ($l in (Read-NvLines $file)) {
    $t = ''
    if ($l -match '^## (?!\{)(.+)$') { $t = $Matches[1] -replace '^\d{4}-\d\d-\d\d[^:]{0,12}:\s*', '' }
    elseif ($l -match '^\|\s*\d{4}-\d\d-\d\d') { $c = @($l.Trim().Trim('|') -split '\|'); if ($c.Count -gt $col) { $t = $c[$col] } }
    elseif ($l -match '^\|') { $h = @($l.Trim().Trim('|') -split '\|' | ForEach-Object { $_.Trim() }); for ($i = 0; $i -lt $h.Count; $i++) { if ($h[$i] -match '(?i)lesson') { $col = $i } } }
    $t = $t.Trim()
    if ($t -and $t -notmatch '(?i)withdrawn') { if ($t.Length -gt 160) { $t = $t.Substring(0, 157) + '...' }; $out += "- $t" }
  }
  return $out
}

# Automatic tags: the project tags a text mentions most (at least $min times), top $max. Marked "auto" by callers.
function Get-AutoTags([string]$text, [string[]]$tags, [int]$max = 3, [int]$min = 2) {
  $scores = @()
  foreach ($t in $tags) {
    $stem = $t
    foreach ($suf in @('ing', 'ed', 'es', 's')) { if ($stem.Length -gt ($suf.Length + 3) -and $stem.EndsWith($suf)) { $stem = $stem.Substring(0, $stem.Length - $suf.Length); break } }
    $rx = '(?<![\p{L}\p{N}])' + [regex]::Escape($stem).Replace('\ ', '[\s-]') + '[\p{L}]*'
    $n = [regex]::Matches($text, $rx, 'IgnoreCase').Count
    if ($n -ge $min) { $scores += [pscustomobject]@{ T = $t; N = $n } }
  }
  return @($scores | Sort-Object -Property N -Descending | Select-Object -First $max | ForEach-Object { $_.T })
}
