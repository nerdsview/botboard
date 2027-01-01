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
# A folder as one word of a command line. A whole drive ("E:\") ends in a \ that would swallow the closing quote: it gets a second one.
function Format-NvArg([string]$p) { return '"' + $p + $(if ($p.EndsWith('\')) { '\' }) + '"' }
# Runs the backup in the background: it never holds up a chat. $why is written in the backup's status.
function Start-NvBackup([string]$proj, [string]$why = '', [switch]$BeforeCondense, [switch]$AtEnd) {
  $a = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$(Join-Path $PSScriptRoot 'backup_v1.ps1')`"", '-Project', (Format-NvArg $proj))
  if ($why) { $a += @('-Why', "`"$why`"") }
  # Big projects on a slower plan ("backup_every_days" above 1): before condensing, only when one is due anyway.
  if ($BeforeCondense -and (Get-BackupEvery (Join-Path $proj 'BotBoard')) -le 1) { $a += @('-Force', '-MinGapMinutes', '30') }
  # A chat ended: the day's work goes in the same day (12-27), if something changed and the last one is over 3 hours old.
  if ($AtEnd) { if ((Get-BackupEvery (Join-Path $proj 'BotBoard')) -gt 1) { return }; $a += @('-IfChanged', '-MinGapMinutes', '180') }
  Start-Process -FilePath 'powershell' -WindowStyle Hidden -ArgumentList $a
}

# Big files in backups (12-28). A big file that hasn't changed goes in once; later backups say in a list of their own which earlier
# backup holds it. The list is a page inside the zip, readable by people too. One row per big file: path, size, time, backup.
$NvBigList = 'BIG_FILES_IN_THIS_BACKUP.txt'
function Read-NvBigList([string]$zipFile) {
  $o = New-Object System.Collections.Generic.List[object]
  if (-not $zipFile -or -not [IO.File]::Exists($zipFile)) { return ,$o }
  Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
  $z = [IO.Compression.ZipFile]::OpenRead($zipFile)
  try {
    $e = $z.GetEntry($NvBigList); if (-not $e) { return ,$o }
    $r = New-Object IO.StreamReader($e.Open(), [Text.Encoding]::UTF8); try { $t = $r.ReadToEnd() } finally { $r.Dispose() }
    foreach ($l in $t.Replace("`r`n", "`n").Split("`n")) { $c = $l.Split("`t"); if ($c.Count -eq 4 -and $c[1] -match '^\d+$') { $o.Add([pscustomobject]@{ Path = $c[0]; Size = [long]$c[1]; Ticks = [long]$c[2]; Zip = $c[3] }) } }
  } finally { $z.Dispose() }
  return ,$o
}

# A project's zips, newest first, by the time in their names. One from the future was made while the computer's clock was wrong: last.
function Test-NvFuture([string]$name) { if ($name -match '_(\d{4}-\d\d-\d\d)_\d{4}\.zip$') { try { return ([datetime]::ParseExact($Matches[1], 'yyyy-MM-dd', $null) -gt (Get-Date).AddDays(1)) } catch {} }; return $false }
function Get-NvNewestFirst($list) { return @($list | Sort-Object @{ Expression = { if (Test-NvFuture $_.Name) { 0 } else { 1 } }; Descending = $true }, @{ Expression = { $_.Name }; Descending = $true }) }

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
    # Chats write it in their own words (pottery project, 12-29: "no longer needed" still counted as waiting). "Partly answered" stays open, unless it goes on to
    # say it isn't needed any more. 01-01: "replaced by" and "went with it" (the chat took its own suggested answer) are closed too.
    if ($r.Count -ge 5 -and $r[4] -match '(?i)^\W*(answered|done|dropped|closed|solved|settled|resolved|skipped|withdrawn|retired|cancell?ed|not needed|no longer|moot|overtaken|superseded|decided|replaced|went with)\b|\bno longer needed\b') { continue }
    $out += [pscustomobject]@{ Since = $r[0]; What = $r[1]; Suggest = $(if ($r[2] -match '^\W*(-|none|n/?a)?\W*$') { '' } else { $r[2] }); Blocks = ($r.Count -ge 5 -and $r[4] -match '(?i)\b(blocks|blocking|stops (the )?work|stops everything)\b' -and $r[4] -notmatch "(?i)\b(not|nothing|no longer) (block|stop)|n't (block|stop)") }
  }
  # Oldest first; rows without a date after those, in the page's own order.
  $k = 0; foreach ($o in $out) { $o | Add-Member -NotePropertyName Order -NotePropertyValue ("{0}{1:0000}" -f $(if ($o.Since -match '(\d{4}-\d\d-\d\d)') { $Matches[1] } else { '9999-99-99' }), $k++) }
  return @($out | Sort-Object Order)   # callers wrap it in @(): a leading comma here once made every board show one waiting row
}

# Where the start step leaves a new chat's first line for the before-message step, which hands it over beside the owner's
# first message (audit item 12: from the start note alone, 2 of 11 test chats opened with it). $null = no usable id.
function Get-FirstLineFile([string]$session) { return (Get-ChatFile 'first' $session) }
# Small notes the steps leave each other about one chat, in the temp folder: "first" (its first line), "said" (what the owner
# typed lately, as plain words, to know which files they named), "rules" (the rules it was handed), "plan" (turned back once
# while planning), "back" (what the safety check handed back to the AI once). Deleted when the chat ends; the start step clears what is left after a week.
function Get-ChatFile([string]$kind, [string]$session) {
  $id = $session -replace '[^A-Za-z0-9-]', ''
  if (-not $id) { return $null }
  return (Join-Path ([IO.Path]::GetTempPath()) "botboard_${kind}_$id.txt")
}

# The owner's real words (12-27). In a Claude Project the app wraps every message: <wake> holds what the owner typed, word for
# word; <relay> comes from another Claude chat, and only the parts marked author="user" are the owner's. Without this, saved
# chats said "no owner message found", and a note from another chat could pass for the owner's word.
#   Project: it came through a Project. Relay: written by another chat. Items: the owner's messages (Id, Text, Main). Other: the rest.
function Get-OwnerWords([string]$raw) {
  $r = [pscustomobject]@{ Project = $false; Relay = $false; Items = @(); Other = '' }
  $t = [regex]::Replace([string]$raw, '(?s)<system-reminder>.*?</system-reminder>', '').Trim()
  if (-not $t) { return $r }
  $attr = { param($a, $n) if ($a -match ('(?:^|\s)' + $n + '="([^"]*)"')) { $Matches[1] } else { '' } }
  # The app starts a longer text on its own line and moves all of it in by the same amount: only that much is taken off again.
  $clean = { param($s)
    if ($s -match '^[ \t]*\r?\n') {
      $in = 99; foreach ($l in $s.Split("`n")) { if ($l.Trim()) { $in = [Math]::Min($in, $l.Length - $l.TrimStart(' ', "`t").Length) } }
      if ($in -gt 0 -and $in -lt 99) { $s = [regex]::Replace($s, "(?m)^[ \t]{1,$in}", '') }
    }
    [Net.WebUtility]::HtmlDecode($s).Trim() }
  if ($t -match '^<wake\b') {
    $r.Project = ($t -match '<project\b[^>]*\btype="project"'); $set = $false; $byOther = $false; $others = 0
    foreach ($m in [regex]::Matches($t, '(?s)<message\b([^>]*)>(.*?)</message>')) {
      $a = $m.Groups[1].Value; $x = & $clean $m.Groups[2].Value; if (-not $x) { continue }
      $trust = & $attr $a 'trust'; $go = ((& $attr $a 'trigger') -eq 'true')
      if ((& $attr $a 'from') -eq 'human' -and (-not $trust -or $trust -eq 'principal')) { $r.Items += [pscustomobject]@{ Id = (& $attr $a 'id'); Text = $x; Main = $go }; if ($go) { $set = $true } }
      else { $r.Other += "$x`n"; $others++; if ($go) { $byOther = $true } }
    }
    # Woken by someone else, or by nobody it names while others wrote too: an older message of the owner's in there is not a new yes.
    if (-not $set -and ($byOther -or $others)) { $r.Relay = $true }
    elseif (-not $set) { foreach ($q in $r.Items) { $q.Main = $true } }
    return $r
  }
  if ($t -match '^<relay\b') {
    $r.Project = $true; $r.Relay = $true
    foreach ($m in [regex]::Matches($t, '(?s)<cited\b([^>]*)>(.*?)</cited>|<note>(.*?)</note>')) {
      $a = $m.Groups[1].Value; $x = & $clean ($m.Groups[2].Value + $m.Groups[3].Value); if (-not $x) { continue }
      if ((& $attr $a 'author') -eq 'user') { $r.Items += [pscustomobject]@{ Id = (& $attr $a 'id'); Text = $x; Main = $false } } else { $r.Other += "$x`n" }
    }
    return $r
  }
  # Notes the app itself puts in, not the person's words: their names hold a - or a _. ("<3 this" and a pasted <p> are the owner's.)
  if ($t -match '^<(?!pasted_content\b)/?[A-Za-z][A-Za-z0-9]*[-_][\w-]*[\s/>]' -or $t -match '^\s*# AGENTS\.md instructions' -or $t -match '^\[(Request interrupted|Your previous response had no visible output)') { return $r }
  $r.Items = @([pscustomobject]@{ Id = ''; Text = $t; Main = $true })
  return $r
}

# Words that turn a mention into the opposite of a yes: "never open X", "hands off X", "did you read X?" (audit 12-28). For Get-PlainWords text.
$NvNotRx = ' (\w+n t|dont|wont|cant|mustnt|not|never|no|none|nothing|nobody|cannot|without|avoid|except|skip|ignore|leave|stop|private|personal|secret|confidential|sensitive|rather|hands off|stay out|keep out|keep away|stay away|away from|off limits|other than|apart from|instead of|(did|have|had|has) (you|he|she|they|it|anyone|somebody|someone)|why) '

# What the owner typed themselves in a message: without what they pasted, quoted, or forwarded from an email.
function Get-TypedWords([string]$t) {
  # A paste ends at the tag with its own number. Without one: at the last closing tag, since the paste itself may hold one.
  for ($n = 0; $n -lt 50; $n++) {
    $m = [regex]::Match($t, '<pasted_content\b([^>]*)>'); if (-not $m.Success) { break }
    $from = $m.Index + $m.Length; $end = $t.Length; $id = $m.Groups[1].Value.Trim()
    $k = if ($id) { $t.IndexOf("</pasted_content $id>", $from) } else { -1 }
    if ($k -ge 0) { $end = $k + "</pasted_content $id>".Length } else { $k = $t.LastIndexOf('</pasted_content'); if ($k -ge $from) { $e = $t.IndexOf('>', $k); if ($e -gt 0) { $end = $e + 1 } } }
    $t = $t.Substring(0, $m.Index) + "`n" + $t.Substring($end)
  }
  # A forwarded or answered email: everything from its first line on. Its top is a From line with another such line close below it, also in
  # other languages or in bold, and it has a date, a subject or an address in it. "From: Boston / To: Denver", a "Subject:" on its own, or
  # "On page 3 you wrote this:" is the owner talking (audit 12-28).
  $hd = '[ \t>*_]*'; $fr = "$hd(From|Van|Von|De|Da|Fra)$hd\s?:$hd\S[^\n]*"; $sub = '(Sent|Date|Subject|Cc|Verzonden|Datum|Onderwerp|Gesendet|Betreff|Envoy\S|Objet|Enviado|Asunto|Oggetto)'
  $when = '(?:(?:19|20)\d\d|\d{1,2}[:.]\d\d|@)'   # a year, a time or an address
  foreach ($rx in @(
    "(?ims)^$hd-{2,}\s*(Original|Forwarded|Oorspronkelijk|Doorgestuurd|Urspr\S+|Weitergeleitet)\S*\s*(message|bericht|nachricht)?\s*-{2,}.*\z",
    "(?ims)^$fr\n([^\n]*\n){0,3}?$hd$sub$hd\s?:.*\z",                                            # From, then Sent, Date or Subject
    "(?ims)^$hd$sub$hd\s?:[^\n]*\n([^\n]*\n){0,3}?$fr(\n|\z).*\z",                             # or the other way round
    "(?ims)^(?=[^\n]*(\n[^\n]*)?$when)$fr\n$hd(To|Aan|An|Para)$hd\s?:.*\z",                    # From and To, with a date or an address
    "(?ims)^(On|Op|Am|Le|El|Il)\s(?=[^\n]*$when)[^\n]{6,200}(\n[^\n]{0,160})?\b(wrote|schreef|schrieb|a \Scrit|escribi\S|ha scritto)\b[^\n]{0,80}:[ \t]*(\n|\z).*\z"
  )) { $t = [regex]::Replace($t, $rx, '') }
  return [regex]::Replace($t, '(?m)^\s*>.*$', '').Trim()
}

# Planning or building: the "**Now:** ..." line near the top of PLAN.md. '' = no such line (a board from before 12-27) or not filled in.
function Get-PlanState([string]$base) {
  $f = Join-Path $base 'PLAN.md'
  if (-not [IO.File]::Exists($f)) { return '' }
  $n = 0
  foreach ($l in (Read-NvLines $f)) {
    if (++$n -gt 40) { break }
    if ($l -match '^\W*Now:\W*(.+)$') { $s = $Matches[1].Trim(); if ($s -match '\{') { return '' }; return $s }
  }
  return ''
}
# Letters and digits only, small: "Pot%20Gauge - Plan.md" and "pot gauge plan" compare as the same words.
function Get-PlainWords([string]$s) { try { $s = [Uri]::UnescapeDataString($s) } catch {}; return ([regex]::Replace($s.ToLowerInvariant(), '[^\p{L}\p{N}]+', ' ').Trim()) }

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

# A copy of a page before BotBoard's own steps change it: same place and names as the safety check's, so "Put it back"
# finds it. The log says "own update", so it doesn't count as an AI changing something.
function Save-NvCopy([string]$base, [string]$full) {
  try {
    $root = Split-Path $base -Parent; $rel = $full.Substring($root.TrimEnd('\').Length).TrimStart('\'); $ext = [IO.Path]::GetExtension($rel)
    $dir = Join-Path (Join-Path $base 'copies') (Get-Date -Format 'yyyyMMdd'); [void][IO.Directory]::CreateDirectory($dir)
    $stem = ($rel.Substring(0, $rel.Length - $ext.Length) -replace '[\\/:]', '__') + '__' + (Get-Date -Format 'HHmmss'); $to = Join-Path $dir ($stem + $ext); $k = 2
    while ([IO.File]::Exists($to)) { $to = Join-Path $dir ($stem + "_$k" + $ext); $k++ }
    [IO.File]::Copy($full, $to)
    try { [IO.File]::AppendAllText((Join-Path $base 'guard_log.txt'), "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') own update, copy kept: $rel -> $to`r`n", (New-Object Text.UTF8Encoding $false)) } catch {}
    return $true
  } catch { return $false }
}

# --- What the owner decided stays put (12-29) ---
# The pages that hold the owner's decisions, dropped ideas, start page, rules (the Always list in PLAN.md) and saved processes.
function Get-KeptPages([string]$base) {
  $o = @('DECISIONS.md', 'RULED_OUT.md', 'START_PAGE.md', 'PLAN.md' | ForEach-Object { Join-Path $base $_ })
  try { $o += @([IO.Directory]::GetFiles((Join-Path $base 'How we do things'), '*.md') | Where-Object { [IO.Path]::GetFileName($_) -ne 'README.md' }) } catch {}
  return $o
}
# What a page would lose if $old became $new: names of entries that are gone or reworded. Adding is never a loss, and neither is a line
# that only got longer, one marked unconfirmed (not the owner's yet), a tags line, "Where things stand", or our own blank page's text.
# Of PLAN.md only the Always list counts: tasks come and go.
$NvUnconfRx = '(?i)\(\s*unconfirmed\b|\bunconfirmed[.\s]*[)\]]|\*\*unconfirmed\b|[|:\u2014-]\s*unconfirmed\b[.\s*|]*$|^\W*unconfirmed\b'   # marked so, not just a line that has the word in it
function Get-PageLoss([string]$rel, [string]$old, [string]$new, [string]$blank = '') {
  $norm = { param($t) @($t.Replace("`r", '').TrimStart([char]0xFEFF).Split("`n") | ForEach-Object { [regex]::Replace($_.Trim(), '\s+', ' ') }) }
  $have = New-Object System.Collections.Generic.HashSet[string]; $nl = @(& $norm $new)
  foreach ($l in $nl) { [void]$have.Add($l) }
  foreach ($l in (& $norm $blank)) { [void]$have.Add($l) }
  $all = "`n" + ($nl -join "`n") + "`n"; $page = [IO.Path]::GetFileName($rel); $head = ''; $h2 = ''; $out = New-Object System.Collections.Generic.List[string]
  foreach ($l in (& $norm $old)) {
    if ($l -match '^(##+) ') { $head = $l.TrimStart('#').Trim(); if ($Matches[1] -eq '##') { $h2 = $head } }
    if (-not $l -or $l -match '^[-=|: ]+$' -or $have.Contains($l) -or $l -match '(?i)^(\*\*)?Tags:|^(\|\s*)?\{' -or $l -match $NvUnconfRx -or $head -match $NvUnconfRx) { continue }
    if ($page -eq 'DECISIONS.md' -and $head.StartsWith('{')) { continue }
    if ($page -eq 'PLAN.md' -and ($h2 -notmatch '(?i)^Always' -or $l -match '^#' -or $l -match '\{[^}]*\}')) { continue }
    if ($page -eq 'START_PAGE.md' -and ($head -match '(?i)^Where things stand' -or $l -match '^\*\*(Where the work is|Bot Board):\*\*')) { continue }
    # Only got longer: the old words are all still there, and nothing was glued to the last one ("5000" is not in "50000").
    $longer = $false
    if ($l.Length -ge 12) { for ($i = $all.IndexOf("`n" + $l, [StringComparison]::Ordinal); $i -ge 0; $i = $all.IndexOf("`n" + $l, $i + 1, [StringComparison]::Ordinal)) { if ($all.Substring($i + 1 + $l.Length, [Math]::Min(2, $all.Length - $i - 1 - $l.Length)) -match '^(\s|[.,;:!?)|*"][\s*]|$)') { $longer = $true; break } } }
    if ($longer) { continue }
    # A table row that got something added inside one of its cells (01-01: "Partly reopened ..." in the reason of a dropped idea raised a false alarm).
    if ($l -match '^\|.*\|$') {
      $c0 = $l.Trim('|').Split('|'); foreach ($r1 in $nl) {
        if (-not $r1.StartsWith('|')) { continue }; $c1 = $r1.Trim('|').Split('|'); if ($c1.Count -ne $c0.Count) { continue }; $same = $true
        for ($i = 0; $i -lt $c0.Count -and $same; $i++) { $x0 = $c0[$i].Trim(); $x1 = $c1[$i].Trim(); $same = ($x1 -ceq $x0 -or ($x0 -and $x1.StartsWith($x0, [StringComparison]::Ordinal) -and $x1.Substring($x0.Length) -match '^(\s|[.,;:!?)*"]+(\s|$))')) }
        if ($same) { $longer = $true; break }
      }
      if ($longer) { continue }
    }
    $what = $(if ($page -eq 'DECISIONS.md' -and $head) { $head } elseif ($l -match '^\|\s*\d{4}-[^|]*\|\s*([^|]+?)\s*\|') { $Matches[1] } else { $l -replace '\*\*', '' })
    if ($what.Length -gt 90) { $what = $what.Substring(0, 87) + '...' }
    if (-not $out.Contains($what)) { $out.Add($what) }
  }
  return $out.ToArray()   # callers wrap it in @()
}
# The blank page the add-on came with, for a page of the Bot Board ('' = none).
function Get-BlankPage([string]$rel) {
  $f = Join-Path (Split-Path $PSScriptRoot -Parent) ('skills\setup\templates\home_base\' + $rel); if (-not [IO.File]::Exists($f)) { return '' }
  try { return (Read-NvText $f) } catch { return '' }
}
# How a page is now, in one short word ('none' = not there), whatever its line ends.
function Get-PageMark([string]$file) {
  if (-not [IO.File]::Exists($file)) { return 'none' }
  return (Get-TextMark (Read-NvText $file))
}
function Get-TextMark([string]$t) {
  $h = [Security.Cryptography.SHA256]::Create()
  try { return ([BitConverter]::ToString($h.ComputeHash([Text.Encoding]::UTF8.GetBytes($t.Replace("`r", '').TrimStart([char]0xFEFF)))) -replace '-', '').Substring(0, 24) } finally { $h.Dispose() }
}
# The owner was asked about a change to a page: what the page was, and what it would become ('' = can't tell). The answer isn't told to us, but
# the page shows it: changed = yes, so the look below needn't bring it up; still the same = no, and then a script that does it anyway counts
# as a loss (review 12-29: after a No, the same change by a script went by unseen).
function Add-AskedPage([string]$base, [string]$file, [string]$sid, [string]$after) {
  $ls = Join-Path $base 'copies\last_seen'; [void][IO.Directory]::CreateDirectory($ls); $rel = $file.Substring($base.TrimEnd('\').Length + 1)
  [IO.File]::AppendAllText((Join-Path $ls '_asked.txt'), "$rel|$sid|$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')|$(Get-PageMark $file)|$after`n", (New-Object Text.UTF8Encoding $false))
}
function Resolve-AskedPages([string]$base, [string]$sid) {
  $dir = Join-Path $base 'copies\last_seen'; $af = Join-Path $dir '_asked.txt'; if (-not [IO.File]::Exists($af)) { return }
  $u = New-Object Text.UTF8Encoding $false; $stay = New-Object System.Collections.Generic.List[string]
  try { $rows = @((Read-NvText $af).Split("`n") | Where-Object { $_.Trim() }) } catch { return }
  foreach ($row in $rows) {
    try {
      $c = $row.TrimEnd("`r").Split('|'); if ($c.Count -lt 5) { continue }
      $p = Join-Path $base $c[0]; $seen = Join-Path $dir ($c[0].Replace('\', '__')); $now = Get-PageMark $p
      if ($now -eq $c[3]) {   # nothing happened: refused. Another chat's box may still be open, so that one waits (an hour at most).
        $age = 999; try { $age = ((Get-Date) - [datetime]::ParseExact($c[2], 'yyyy-MM-dd HH:mm:ss', [Globalization.CultureInfo]::InvariantCulture)).TotalMinutes } catch {}
        if ($c[1] -ne $sid -and $age -lt 60) { $stay.Add($row) }
        continue
      }
      if ($c[4] -and $c[4] -ne $now) { continue }   # changed, but not into what was asked: looked at as any other change
      if ($now -eq 'none') { if ([IO.File]::Exists($seen)) { [IO.File]::Delete($seen) } } else { [IO.File]::WriteAllText($seen, (Read-NvText $p), $u) }
    } catch {}
  }
  try { if ($stay.Count) { [IO.File]::WriteAllText($af, ($stay -join "`n") + "`n", $u) } else { [IO.File]::Delete($af) } } catch {}
}
# Commands and scripts write these pages without a question; right after, at the owner's next message and at the next chat's start, this
# compares each page with how it was last seen. That also covers other AIs and other chats, which have no safety check. For each page that lost
# something: its name, what, and a copy of the page as it was. $Keep: only remember how the pages are now.
function Test-KeptPages([string]$base, [switch]$Keep, [string]$Sid = '') {
  $r = @(); $dir = Join-Path $base 'copies\last_seen'; $u = New-Object Text.UTF8Encoding $false
  Resolve-AskedPages $base $Sid
  $pages = @(Get-KeptPages $base)
  if ([IO.Directory]::Exists($dir)) { try { foreach ($f in [IO.Directory]::GetFiles($dir, 'How we do things__*.md')) { $p1 = Join-Path $base ([IO.Path]::GetFileName($f).Replace('__', '\')); if ($pages -notcontains $p1) { $pages += $p1 } } } catch {} }
  foreach ($p in $pages) {
    try {
      $rel = $p.Substring($base.TrimEnd('\').Length + 1); $seen = Join-Path $dir ($rel.Replace('\', '__'))
      $now = $null; if ([IO.File]::Exists($p)) { $now = Read-NvText $p }
      $was = $null; if ([IO.File]::Exists($seen)) { $was = Read-NvText $seen }
      if ($null -ne $was -and -not $Keep -and $now -cne $was) {
        $lost = @(if ($null -eq $now -or -not $now.Trim()) { 'the whole page' } else { Get-PageLoss $rel $was $now (Get-BlankPage $rel) })
        if ($lost.Count) {
          $d1 = Join-Path $base ('copies\' + (Get-Date -Format 'yyyyMMdd')); [void][IO.Directory]::CreateDirectory($d1)
          $c1 = Join-Path $d1 ('BotBoard__' + $rel.Replace('\', '__').Replace('.md', '') + '__' + (Get-Date -Format 'HHmmss') + '.md'); $k = 2
          while ([IO.File]::Exists($c1)) { $c1 = $c1 -replace '(_\d+)?\.md$', "_$k.md"; $k++ }
          [IO.File]::WriteAllText($c1, $was, $u)
          try { [IO.File]::AppendAllText((Join-Path $base 'guard_log.txt'), "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') noticed: BotBoard\$rel lost: $($lost -join ' / ') | as it was -> $c1`r`n", $u) } catch {}
          $r += [pscustomobject]@{ Page = $rel; Lost = $lost; Copy = $c1 }
        }
      }
      if ($null -eq $now) { if ($null -ne $was) { [IO.File]::Delete($seen) } }
      elseif ($now -cne $was) { [void][IO.Directory]::CreateDirectory($dir); $tmp = "$seen.$PID.tmp"; [IO.File]::WriteAllText($tmp, $now, $u); [IO.File]::Copy($tmp, $seen, $true); [IO.File]::Delete($tmp) }
    } catch {}   # open or locked right now: next time
  }
  return $r
}
function Format-PageLoss($list) {
  $t = @($list | ForEach-Object { "$($_.Page): $((@($_.Lost) | Select-Object -First 4 | ForEach-Object { '"' + $_ + '"' }) -join ', ')$(if (@($_.Lost).Count -gt 4) { " and $(@($_.Lost).Count - 4) more" }). The page as it was: $($_.Copy)" })
  return ("Something the owner had on the Bot Board is gone or reworded since BotBoard last looked: " + ($t -join '; ') + '.')
}
