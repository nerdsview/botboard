# NerdsView before-action step, version 1 (chunk 4; outside-review fixes 2026-12-19).
# THE RULE (01-01, 0.2.3): NO BOXES. It keeps copies and carries on, and never stops the owner with a question.
# Why: a verdict of "ask" overrules the owner's own setting. Even on Auto it put up a box with only "Allow once", never "don't ask again": a real
# project got 80 of them in a week, and work stood still for hours. With no verdict, Claude's own permission setting decides, as in any other chat.
# Some things are handed back to the AI once, as a note the owner never sees: deleting what has no copy, changing more at once than copies can be kept of, the owner's originals, BotBoard's own
# program and switch, files that look like keys or passwords, deleting chats, and sending or publishing. Doing it again goes through.
# "guard_mode" in nerdsview_settings.json, for who wants boxes: "ask" = a box for what can't be put back, leaves the computer or is outside (as
# 0.2.2), "careful" = a box for all of the list below, "block" = blocks it.
# Reads the tool call on stdin. What it looks for:
#   1 delete, 2 send/share/publish, 5 outside the project folder, 6 the owner's originals,
#   7 the plan's rules: changing (not adding to) decisions, ruled-out ideas, the start page or a saved process. Asked only when something
#     the owner has there would be gone or reworded (12-29: eight boxes in one evening for writing down what he had just said). A command or
#     script that updates these pages goes through with a copy kept; nv_common's Test-KeptPages compares right after and speaks up.
# 3 (private text into an outside service) and 4 (spend, sign up, accept terms) stay written rules,
# except tools that submit forms, which ask. Browser clicks and typing are not checked (D40: ~1 s per click); written rules only.
# Before a change to a file inside the project (file tools, and shell commands that write, move or delete files
# they name or reach with a wildcard or a loop) it keeps a copy in BotBoard\copies\; too many files for that? Then the AI makes a backup first (01-01).
# Best effort: a shell command can still reach files this can't see.
# PowerShell only. Never breaks the chat. Outside a Bot Board it stays out of the way. Inside one, if the check
# itself fails, it says so in guard_log.txt and leaves the step to Claude's own permission setting ("ask" and up: a box).
$ErrorActionPreference = 'Stop'
$utf8 = New-Object Text.UTF8Encoding $false

function Get-Full([string]$p, [string]$base, [switch]$Exact) {   # -Exact: the word is taken apart already, every sign in it belongs to the name
  if (-not $p) { return $null }
  if (-not $Exact) {
    # "New folder (2)" and "'90s photos" are names too: signs around it go only when nothing is called that (review 12-31).
    if ($p -match '[)'',;]') { $f1 = Get-Full $p.Trim().Trim('"') $base -Exact; if ($f1 -and ([IO.File]::Exists($f1) -or [IO.Directory]::Exists($f1))) { return $f1 } }
    $p = $p.Trim().Trim('"', "'").TrimEnd(',', ')', ';')
  }
  if (-not $p) { return $null }
  if ($p -match '^/([a-zA-Z])/(.*)$') { $p = $Matches[1] + ':\' + $Matches[2] }   # Git Bash style /c/...
  if ($p.StartsWith('~')) { $p = $HOME + $p.Substring(1) }
  try {
    if (-not [IO.Path]::IsPathRooted($p)) { $p = Join-Path $base $p }
    return [IO.Path]::GetFullPath($p.Replace('/', '\'))
  } catch { return $null }
}
function Test-Under([string]$p, [string]$root) {
  if (-not $p -or -not $root) { return $false }
  $r = $root.TrimEnd('\') + '\'
  return ($p.TrimEnd('\') + '\').StartsWith($r, [StringComparison]::OrdinalIgnoreCase)
}
function Write-Log([string]$msg) {
  if (-not $script:log) { return }
  $line = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + ' ' + $msg + "`r`n"
  for ($i = 1; $i -le 4; $i++) {
    try { [IO.File]::AppendAllText($script:log, $line, $utf8); return } catch { Start-Sleep -Milliseconds (40 * $i) }
  }
}
# Names with accents or other alphabets go out as \uXXXX: the computer's own code page garbled them (review 12-24).
function ConvertTo-PlainJson($o) {
  return [regex]::Replace(($o | ConvertTo-Json -Compress -Depth 5), '[^\x00-\x7F]', { param($m) '\u{0:x4}' -f [int][char]$m.Value })
}
function Get-GuardMode {
  $m0 = 'quiet'
  $cfg = Join-Path $script:base 'nerdsview_settings.json'
  try { if (Test-Path -LiteralPath $cfg) { $c = Get-Content -LiteralPath $cfg -Raw -Encoding UTF8 | ConvertFrom-Json; if ($c.guard_mode) { $m0 = ([string]$c.guard_mode).Trim().ToLowerInvariant() } } } catch {}
  $order = @('quiet', 'ask', 'careful', 'block'); if ($order -notcontains $m0) { $m0 = 'quiet' }
  $e0 = [string]$env:BOTBOARD_GUARD_MODE; if ($order -contains $e0 -and $order.IndexOf($e0) -gt $order.IndexOf($m0)) { return $e0 }   # for tests; can only make it stricter
  return $m0
}
function Send-Verdict([string]$why) {
  if ((Get-GuardMode) -eq 'block') {
    $eb = $utf8.GetBytes($why + ' Ask the owner in one plain sentence. If they say yes, tell them to run it themselves or to allow it.' + "`r`n")
    $es = [Console]::OpenStandardError(); $es.Write($eb, 0, $eb.Length); $es.Flush()
    Write-Log "blocked: $($script:tool) | $why"
    exit 2
  }
  $out = @{ hookSpecificOutput = @{ hookEventName = 'PreToolUse'; permissionDecision = 'ask'; permissionDecisionReason = $why } }
  [Console]::Out.Write((ConvertTo-PlainJson $out))
  [Console]::Out.Flush()
  # The log can't know the answer: a chat once noted a delete as done that the owner had refused (audit 12-21).
  Write-Log "asked: $($script:tool) | (box shown; may not have been done) $why"
  exit 0
}
# Handed back to the AI, once: no box, the owner sees nothing of it. What was handed back is kept until the owner's next message (listen_v1), so
# the same thing goes through the second time. Never three in a row (Claude's Auto setting starts asking the owner then), and ten a message at most.
# The note file: "<how many in a row>|<what>" for each one handed back, "." for a step that came after it. $false = go on.
function Send-Back($items) {
  $mk = Get-ChatFile 'back' ([string]$script:in1.session_id); if (-not $mk) { return $false }
  try {
    $had = @(); if ([IO.File]::Exists($mk)) { $had = @((Read-NvText $mk).Split("`n") | Where-Object { $_ -match '^\d\|' } | ForEach-Object { $_.Substring(2) }) }
    $new = @($items | Where-Object { $had -notcontains $_.Key } | Select-Object -First 3); $row = $script:backRow + 1
    if (-not $new.Count -or $row -gt 2 -or $had.Count -ge 10) { return $false }
    [IO.File]::AppendAllText($mk, (($new | ForEach-Object { "$row|$($_.Key)`n" }) -join ''), $utf8)
  } catch { return $false }
  $txt = "BotBoard (a note to you; the owner sees no box and needn't hear about this): " + (($new | ForEach-Object { "$($_.Why) $($_.Do)" }) -join ' ')
  [Console]::Out.Write((ConvertTo-PlainJson @{ hookSpecificOutput = @{ hookEventName = 'PreToolUse'; permissionDecision = 'deny'; permissionDecisionReason = $txt } })); [Console]::Out.Flush()
  foreach ($x in $new) { Write-Log "handed back once: $($script:tool) | $($x.Why)" }
  return $true
}
# A copy before a change. Name: <path with \ as __>__<HHmmss><extension>, so it still opens with a double-click.
# Returns $true when kept (or not needed), $false when it could not be kept.
function Save-Copy([string]$full, [switch]$Net) {
  try {
    $len = (Get-Item -LiteralPath $full).Length
    if ($len -gt 100MB) { Write-Log "no copy (over 100 MB): $full"; return $true }
    $rel = $(if (Test-Under $full $script:cwd) { $full.Substring($script:cwd.TrimEnd('\').Length).TrimStart('\') } else { 'outside this project\' + $full.Replace(':', '') })
    $ext = [IO.Path]::GetExtension($rel)
    $stem = ($rel.Substring(0, $rel.Length - $ext.Length)) -replace '[\\/:]', '__'
    $dir = Join-Path (Join-Path $script:base 'copies') (Get-Date -Format 'yyyyMMdd')
    $name = $stem + '__' + (Get-Date -Format 'HHmmss') + $ext
    if (($dir.Length + $name.Length) -gt 240) {   # long paths: shorten the name, keep it findable by file name
      $h = [BitConverter]::ToString((New-Object Security.Cryptography.MD5CryptoServiceProvider).ComputeHash($utf8.GetBytes($rel))).Replace('-', '').Substring(0, 6)
      $short = [IO.Path]::GetFileNameWithoutExtension($rel)
      $room = [Math]::Max(8, 240 - $dir.Length - 20 - $ext.Length)
      if ($short.Length -gt $room) { $short = $short.Substring(0, $room) }
      $name = $short + '__' + $h + '__' + (Get-Date -Format 'HHmmss') + $ext
    }
    # Still the same as a copy from earlier today: that one will do (audit 12-29: six commands that only read a 9 MB file kept 54 MB).
    if ($null -eq $script:copiedToday) {
      $script:copiedToday = @{}
      if ([IO.Directory]::Exists($dir)) { foreach ($f in (New-Object IO.DirectoryInfo $dir).GetFiles()) { $kn = $f.Name -replace '__\d{6}(_\d+)?(?=\.[^.]*$|$)', ''; if (-not $script:copiedToday.ContainsKey($kn)) { $script:copiedToday[$kn] = New-Object System.Collections.Generic.List[object] }; $script:copiedToday[$kn].Add($f) } }
    }
    $now1 = New-Object IO.FileInfo $full
    foreach ($f in $script:copiedToday[($name -replace '__\d{6}(?=\.[^.]*$|$)', '')]) {   # no @( ) here: 5.1 can't put this kind of list in one
      if ($f -and $f.Length -eq $now1.Length -and $f.LastWriteTimeUtc -eq $now1.LastWriteTimeUtc) { if (-not $Net) { Write-Log "copy kept: $rel -> $($f.FullName)" }; $script:copyMade = $true; return $true } }
    $dest = Join-Path $dir $name
    $k = 2   # two changes to one file in the same second: keep both copies
    while (Test-Path -LiteralPath $dest) { $dest = Join-Path $dir (([IO.Path]::GetFileNameWithoutExtension($name)) + "_$k" + $ext); $k++ }
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    Copy-Item -LiteralPath $full -Destination $dest -Force
    Write-Log "$(if ($Net) { 'safety copy' } else { 'copy kept' }): $rel -> $dest"
    $script:copyMade = $true
    return $true
  } catch { Write-Log "copy FAILED: $full : $($_.Exception.Message)"; return $false }
}

$script:afterMark = ''; $script:in1 = $null; $script:backRow = 0; $script:log = $null; $script:base = $null; $script:cwd = $null; $script:tool = ''
$script:plugRoot = Split-Path $PSScriptRoot -Parent   # the add-on's own folder (scripts\..)
$inBoard = $false
try {
  $raw = (New-Object IO.StreamReader([Console]::OpenStandardInput(), $utf8)).ReadToEnd()
  $in = $raw | ConvertFrom-Json; $script:in1 = $in
  . (Join-Path $PSScriptRoot 'nv_common.ps1')
  # $work = where the chat is now (it moves when the chat changes folder); $cwd = the project folder it belongs to.
  $work = if ($in.cwd) { [string]$in.cwd } else { (Get-Location).Path }
  if ($work -match '^/([a-zA-Z])/(.*)$') { $work = $Matches[1] + ':\' + $Matches[2] }
  try { $work = [IO.Path]::GetFullPath($work) } catch {}
  $script:cwd = Find-NvProject $work
  if (-not $script:cwd) { exit 0 }   # no Bot Board: stay out of the way
  $cwd = $script:cwd
  $script:base = Join-Path $cwd 'BotBoard'
  $base = $script:base
  $inBoard = $true
  $script:log = Join-Path $base 'guard_log.txt'
  $script:tool = [string]$in.tool_name
  try { Resolve-AskedPages $base ([string]$in.session_id) } catch {}   # what came of the last question about a page: a yes or a no
  $tool = $script:tool
  $ti = $in.tool_input
  $reasons = New-Object System.Collections.Generic.List[string]
  $toCopy = New-Object System.Collections.Generic.List[string]
  # For the box the owner sees: what a delete names, and whether it may reach more than that.
  $delFiles = New-Object System.Collections.Generic.List[string]
  $delDirs = New-Object System.Collections.Generic.List[string]
  $askedPages = New-Object System.Collections.Generic.List[string]   # pages of the owner's named in the question
  $noted = New-Object System.Collections.Generic.List[string]        # not asked: a copy is kept, and what it did to the page is looked at with the next message
  $isDelete = $false; $isUndo = $false; $delUnknown = $false; $changes = $false
  $quiet = (Get-GuardMode) -eq 'quiet'; $hideHit = New-Object System.Collections.Generic.List[string]   # questions about a file that looks like a key or password
  if ($quiet) { try { $bf = Get-ChatFile 'back' ([string]$in.session_id); if ($bf -and [IO.File]::Exists($bf)) { $bl = @((Read-NvText $bf).Split("`n") | Where-Object { $_ })[-1]; if ($bl -match '^(\d)\|') { $script:backRow = [int]$Matches[1]; [IO.File]::AppendAllText($bf, ".`n", $utf8) } } } catch {} }
  $careful = @('careful', 'block') -contains (Get-GuardMode); $delWhy = ''; $undoWhy = ''; $unpackWhy = ''; $manyOut = $false; $saidAs = @{}; $steps = $null
  # Can be put back, or is for Claude's own permission setting to judge: a question only when set to "careful".
  function Add-Soft([string]$why) { if ($careful) { $reasons.Add($why) } else { Write-Log "not asked: $($script:tool) | $why" } }
  # The last good backup of this project as a list: path -> size and time of every file it holds, or $null. Its own list decides, not its date
  # (review 12-31: photos moved in after it kept their old dates, so they counted as safe).
  function Get-GoodBackup {
    try {
      $b = (Read-NvText (Join-Path $base 'backup_status.json')) | ConvertFrom-Json
      if (-not $b.ok -or -not $b.file) { return $null }
      $zi = New-Object IO.FileInfo ([string]$b.file); if (-not $zi.Exists -or $zi.Length -ne [long]$b.zip_bytes -or ([int]$zi.Attributes -band 0x401000)) { return $null }
      Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
      $h = New-Object 'System.Collections.Generic.Dictionary[string,object]' ([StringComparer]::OrdinalIgnoreCase); $z = [IO.Compression.ZipFile]::OpenRead($zi.FullName)
      try { foreach ($e in $z.Entries) { $h[$e.FullName.Replace('/', '\')] = @($e.Length, $e.LastWriteTime.DateTime.Ticks) } } finally { $z.Dispose() }
      # Big files that didn't change are in an earlier backup: only when that one is still there.
      $there = @{}
      foreach ($q in (Read-NvBigList $zi.FullName)) {
        if ($h.ContainsKey($q.Path)) { continue }
        if (-not $there.ContainsKey($q.Zip)) { $there[$q.Zip] = [IO.File]::Exists((Join-Path $zi.DirectoryName $q.Zip)) }
        if ($there[$q.Zip]) { $h[$q.Path] = @($q.Size, (New-Object DateTime $q.Ticks, 'Utc').ToLocalTime().Ticks) }
      }
      return ,$h
    } catch { return $null }
  }
  function Test-InBackup($held, $fi) {   # is this file, as it is now, in that backup? A zip keeps times to two seconds.
    $r = $fi.FullName.Substring($cwd.TrimEnd('\').Length + 1); $v = $null
    return ($held.TryGetValue($r, [ref]$v) -and $v[0] -eq $fi.Length -and [Math]::Abs($v[1] - $fi.LastWriteTime.Ticks) -lt 21000000)
  }
  # Every file of the project that isn't in it as it is now; $null when there are too many to look at.
  function Get-NewerFiles($held) {
    $got = New-Object System.Collections.Generic.List[object]; $n1 = 0; $c1 = [Diagnostics.Stopwatch]::StartNew(); $cl = $cwd.TrimEnd('\').Length + 1; $v = $null
    $todo = New-Object System.Collections.Generic.Stack[string]; $todo.Push($cwd)
    while ($todo.Count) {
      $d = $todo.Pop()
      foreach ($f in (New-Object IO.DirectoryInfo $d).EnumerateFiles()) {
        if (++$n1 -gt 60000 -or $c1.ElapsedMilliseconds -gt 5000 -or $got.Count -gt 2000) { return $null }
        if (-not $held.TryGetValue($f.FullName.Substring($cl), [ref]$v) -or $v[0] -ne $f.Length -or [Math]::Abs($v[1] - $f.LastWriteTime.Ticks) -ge 21000000) { $got.Add($f) }
      }
      foreach ($sd in [IO.Directory]::EnumerateDirectories($d)) { if (@('.git', 'node_modules', '.venv', '__pycache__') -notcontains [IO.Path]::GetFileName($sd) -and $sd -ine "$base\copies" -and $sd -ine "$base\deleted" -and $sd -ine "$base\saved_chats") { $todo.Push($sd) } }
    }
    return ,$got
  }
  # THE NET (second review, 12-31): what a command does can't always be read from how it's written. So before any command that does more than look,
  # every file of the project that the last backup doesn't hold as it is now gets a copy. $true = all of them are held.
  $netMax = 500; $netBytes = 200MB; $netDay = 400MB
  function Save-Net {
    try {
      $held = Get-GoodBackup; if ($null -eq $held) { $held = New-Object 'System.Collections.Generic.Dictionary[string,object]' ([StringComparer]::OrdinalIgnoreCase) }
      $nw = Get-NewerFiles $held; if ($null -eq $nw) { Write-Log 'safety copies: too many files changed since the last backup'; return $false }
      $dir = Join-Path (Join-Path $base 'copies') (Get-Date -Format 'yyyyMMdd'); $idx = Join-Path $dir '_held.txt'; $have = @{}; $day = 0L; $clw = $cwd.TrimEnd('\').Length + 1
      if ([IO.File]::Exists($idx)) { foreach ($l in [IO.File]::ReadAllLines($idx, $utf8)) { $c = $l.Split('|'); if ($c.Count -eq 4) { $have[$c[0]] = $c[1] + '|' + $c[2]; $day += [long]$c[1] } } }
      $todo = New-Object System.Collections.Generic.List[object]; $sum = 0L; $all = $true
      foreach ($f in $nw) {
        $r = $f.FullName.Substring($clw)
        if ($have[$r] -eq "$($f.Length)|$($f.LastWriteTimeUtc.Ticks)" -or -not (Test-Keepable $f.FullName)) { continue }
        if ($f.DirectoryName.TrimEnd('\') -ieq $base.TrimEnd('\') -and $f.Extension -ne '.md') { continue }   # BotBoard's own small status files
        if ($f.Extension -match '(?i)^\.(log|tmp)$' -and $f.Length -gt 5MB) { continue }
        if ($f.Length -gt 100MB) { $all = $false; continue }
        $todo.Add($f); $sum += $f.Length
      }
      if (-not $todo.Count) { return $all }
      if ($todo.Count -gt $netMax -or $sum -gt $netBytes -or $day + $sum -gt $netDay) { Write-Log "safety copies: not kept, $($todo.Count) files, $([int]($sum / 1MB)) MB (today so far $([int]($day / 1MB)) MB)"; return $false }
      Write-Log "safety copies: $($todo.Count) file(s) changed since the last backup"
      $new = New-Object System.Text.StringBuilder
      foreach ($f in $todo) { $sz = $f.Length; $tk = $f.LastWriteTimeUtc.Ticks; if (Save-Copy $f.FullName -Net) { [void]$new.Append("$($f.FullName.Substring($clw))|$sz|$tk|`n") } else { $all = $false } }
      if ($new.Length) { [IO.File]::AppendAllText($idx, $new.ToString(), $utf8) }
      return $all
    } catch { Write-Log "safety copies: $($_.Exception.Message)"; return $false }
  }
  # Did the owner type it in this chat: "Install BotBoard: ..." or "Update BotBoard"? Then that is the yes.
  function Test-AskedUpdate { try { $sf = Get-ChatFile 'said' ([string]$in.session_id); if (-not $sf -or -not [IO.File]::Exists($sf)) { return $false }
    foreach ($l in ((Read-NvText $sf) -split '[|\n]')) { $l1 = ' ' + $l.Trim() + ' '; if ($l1 -match '(?i)^(.*?) (install|update|upgrade|reinstall)( the| my)? bot ?board ') { return ($Matches[1] + ' ' -notmatch '(?i) (\w+n t|don ?t|dont|do not|not|never|no|without|before|after|if|should|did|does|has|have|how|why|what|when|wait|stop) ' -and $l1 -notmatch '(?i) (yet|later|tomorrow) $') } }   # the newest one decides
    return $false } catch { return $false } }
  function Get-Short([string]$full) {   # a path as the owner knows it: inside the project, without the project's own path
    if ($full.TrimEnd('\') -ieq $cwd.TrimEnd('\')) { return '(this whole project)' }
    if (Test-Under $full $cwd) { return $full.Substring($cwd.TrimEnd('\').Length).TrimStart('\') }
    return $full
  }
  function Join-Names($list) {
    $n = @($list | Select-Object -Unique); $s = ($n | Select-Object -First 3 | ForEach-Object { Get-Short $_ }) -join ', '
    if ($n.Count -gt 3) { $s += " and $($n.Count - 3) more" }
    return $s
  }

  # Places outside the project that need no ask. Documents\BotBoard holds "About you.md" (D27 fix 2).
  # Claude's own notes and plans live under ~\.claude\projects and \plans; the rest of ~\.claude (settings) asks.
  $aboutDir = $(if ($env:NERDSVIEW_HOME) { $env:NERDSVIEW_HOME } else { Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'BotBoard' })
  try { $aboutDir = [IO.Path]::GetFullPath($aboutDir) } catch {}
  # BotBoard's folder, also as a chat may guess it when Documents is inside OneDrive (12-29).
  $homes = @($aboutDir, (Join-Path $HOME 'Documents\BotBoard'), $(if ($env:OneDrive) { Join-Path $env:OneDrive 'Documents\BotBoard' })) | Where-Object { $_ }
  $okOutside = @($env:TEMP, $env:TMP, (Join-Path $HOME '.claude\projects'), (Join-Path $HOME '.claude\plans')) + $homes | Where-Object { $_ }
  # BotBoard's own download, as its page names it, in Downloads (12-29: five boxes for one update of BotBoard itself). Looking at it and
  # downloading it from BotBoard's own page need no question; putting it in place (unzipping over the add-on) still asks, once.
  $ownZip = '(?i)^' + [regex]::Escape($HOME.TrimEnd('\')) + '\\(OneDrive\\)?Downloads\\BotBoard_addon( ?\(\d+\)|[_-]v?[\d.]*\d)*(\.zip)?$'
  $putRx = '(?i)(?<![\w-])(Copy-Item|cp|copy|cpi|Move-Item|mv|move|mi|Set-Content|Out-File|tee|Tee-Object|Rename-Item|ren|Add-Content|Compress-Archive)(?![\w-])|(?<![\w.-])zip\s|(?<![\d&*-])>(?!\s*(/dev/null|\$null|&))'   # puts something somewhere
  function Test-OwnZip([string]$full) {
    if ($full -notmatch $ownZip -or $cmdX -match $putRx) { return $false }
    foreach ($m in [regex]::Matches($cmdX, '(?i)\bhttps?://[^\s"''`)]+')) { if ($m.Value -notmatch '(?i)^https://github\.com/nerdsview/botboard/releases/') { return $false } }
    # Downloading: only from that page, said in full (curl also takes an address without https).
    if ($cmdX -match '(?i)\b(Invoke-WebRequest|Invoke-RestMethod|iwr|irm|curl|wget|Start-BitsTransfer|DownloadFile\w*)\b' -and ($cmdX -notmatch '(?i)https://github\.com/nerdsview/botboard/releases/' -or $cmdX -match '(?i)\b(iwr|irm|curl(\.exe)?|wget|Invoke-WebRequest|Invoke-RestMethod)\s[^;|\n]*?(?<=[\s"''])(?!https://)[\w-]+(\.[\w-]+)+/')) { return $false }
    return $true
  }
  # A path that the command only runs: -File "<path>", & "<path>".
  function Test-OnlyRun([string]$c) {
    $n1 = [regex]::Matches($cmdX, [regex]::Escape($c)).Count
    return ($n1 -and $n1 -eq [regex]::Matches($cmdX, '(?i)(-File\s+|&\s*)["'']?' + [regex]::Escape($c) + '(?=["'']|\s|$)').Count)
  }
  function Test-Outside([string]$full, [switch]$Shell, [switch]$Writes) {
    if (-not $full) { return $false }
    if (Test-Under $full $cwd) { return $false }
    # The add-on itself is in Documents\BotBoard\addon: reading it is fine, changing it asks (review 12-24).
    if ($Writes -or ($Shell -and $script:shellWrites)) { foreach ($h1 in $homes) { if (Test-Under $full (Join-Path $h1 'addon')) { return $true } } }
    foreach ($o in $okOutside) { if (Test-Under $full $o) { return $false } }
    # The Claude app's shared notes folder for chats it opens together (an extra working folder it gives them; real-app check 12-20).
    if ($env:LOCALAPPDATA -and $full -match ('(?i)^' + [regex]::Escape($env:LOCALAPPDATA.TrimEnd('\')) + '\\Claude[^\\]*\\[^\\]+\\side-session-notes(\\|$)')) { return $false }
    # Running NerdsView's own steps. The hook gets no CLAUDE_PLUGIN_ROOT (bench 1b, 12-20), so use this script's own add-on folder too.
    # Only for running them: a command that writes still asks.
    if ($Shell -and -not $script:shellWrites) {
      if ($env:CLAUDE_PLUGIN_ROOT -and (Test-Under $full $env:CLAUDE_PLUGIN_ROOT)) { return $false }
      if ($script:plugRoot -and (Test-Under $full $script:plugRoot)) { return $false }
    }
    return $true
  }
  function Test-Keepable([string]$full) {
    return ((Test-Under $full $cwd) -and -not (Test-Under $full (Join-Path $base 'copies')) -and -not (Test-Under $full (Join-Path $base 'deleted')) -and
            -not (Test-Under $full (Join-Path $base 'saved_chats')) -and ([IO.Path]::GetFileName($full) -ne 'guard_log.txt'))
  }

  # A file outside the project that the owner named in this chat ("add the pot gauge plan from my Downloads"): naming it is the yes to
  # read or copy it (12-27: two boxes for one file he had just asked for). Never for changing it, and never for anything that looks like a secret.
  $said = $null; $secretRx = '(?i)^\.|passw|secret|credential|token|api.?key|private.?key|id_rsa|id_ed25519|wallet|seed.?phrase|recovery|(?<![a-z])(bank|tax|taxes|passport|medical|salary|payslip|ssn|pin)(?![a-z])|social.?security|\.(env|pem|key|ppk|pfx|p12|kdbx)$'
  # Outside the project these ask, also just to look: sign-in keys, Claude's own settings, and what is named like a secret (not every folder with a dot).
  $hideName = 'passw|secret|credential|token|api.?key|private.?key|id_rsa|id_ed25519|wallet|seed.?phrase|recovery.?(code|key|phrase|word)|(?<![a-z])(bank|tax|taxes|passport|medical|salary|payslip|ssn|logins|pins?(?=\.\w+$|$|\\|.?(code|number)))(?![a-z])|social.?security'
  $hideRx = '(?i)\\\.(ssh|aws|azure|gnupg|kube|docker)(\\|$)|\\\.(env[^\\]*|npmrc|netrc|pypirc|git-credentials|claude\.json)$|\\claude_desktop_config\.json$|\\\.claude\\(settings[^\\]*|\.credentials)\.json$|\\[^\\]*(' + $hideName + '|\.(env|pem|key|ppk|pfx|p12|kdbx)$)[^\\]*$'
  function Test-NamedByOwner([string]$full) {
    if (-not $full -or $full.StartsWith('\\') -or -not [IO.File]::Exists($full)) { return $false }   # another computer: not looked up
    $fn = [IO.Path]::GetFileName($full)
    if ($fn -match $secretRx) { return $false }
    if ($null -eq $script:said) { $script:said = ''; try { $sf = Get-ChatFile 'said' ([string]$in.session_id); if ($sf -and [IO.File]::Exists($sf)) { $script:said = Read-NvText $sf } } catch {} }
    if (-not $script:said) { return $false }
    $w = Get-PlainWords ([IO.Path]::GetFileNameWithoutExtension($fn)); $w2 = Get-PlainWords $fn
    # With its ending ("budget.xlsx"): that is the file. Without it, only a name of two words or with a number in it, in a message that is
    # about opening something: "read the pot gauge plan" yes; "my bank details changed", "the plan is fine" no (review 12-28).
    $loose = ($w.Length -ge 6 -and ($w -match ' ' -or $w -match '\d') -and ($w -replace '^(the|my|a|an|our|this) ', '') -match '[ \d]')
    # Naming a file isn't asking for it: "hands off X", "my wife has a file called X". There has to be an asking word in the same sentence, and no
    # "not" of any kind there, nor a "don't open it" or "that's private" in the one before or after (audit 12-28).
    $ask1 = ' (read|open|use|look|check|see|view|add|copy|bring|import|attach|attached|take|grab|get|pull|put|include|compare|summari[sz]e|translate|review|proofread|analy[sz]e|go through|work from|start (from|with)|base|based|fill|edit|update|convert|print|show|tell|explain|find|load|merge|combine|continue|finish|fix|describe|here s|here is) '
    $not2 = ' (\w+n t|dont|never|not|no)( \w+){0,2} (open|read|touch|look|use|copy|share|move|import|upload) | (private|personal|confidential|sensitive|secret|hands off|stay out|off limits|alone) '
    # Each line is one message, newest first; its sentences stand apart with "|". The newest message that names the file decides.
    foreach ($l in $script:said.Split("`n")) {
      $ss = @($l.Split('|') | ForEach-Object { " " + $_.Trim() + " " }); $all = ' ' + ($ss -join ' ') + ' '
      for ($i = 0; $i -lt $ss.Count; $i++) {
        $full1 = ($w2.Length -ge 8 -and $ss[$i].Contains(" $w2 ")); if (-not $full1 -and -not ($loose -and $ss[$i].Contains(" $w "))) { continue }
        if ($ss[$i] -notmatch $ask1 -or $ss[$i] -match $NvNotRx -or ($i -gt 0 -and $ss[$i - 1] -match $not2) -or ($i + 1 -lt $ss.Count -and $ss[$i + 1] -match $not2)) { return $false }
        # The project has a file with this name too? Then they may mean that one, unless they also said where this one is ("from my Downloads").
        $fw = (Get-PlainWords ([IO.Path]::GetFileName([IO.Path]::GetDirectoryName($full)))).TrimEnd('s')
        if ($fw -and $all -match (' ' + [regex]::Escape($fw) + 's? ')) { return $true }
        return (-not (Test-InProject $fn))
      }
    }
    return $false
  }
  function Test-InProject([string]$name) {   # is there a file with this name in the project? Can't tell in time = yes, so it asks
    $sw = [Diagnostics.Stopwatch]::StartNew(); $todo = New-Object System.Collections.Generic.Stack[string]; $todo.Push($cwd)
    while ($todo.Count) {
      if ($sw.ElapsedMilliseconds -gt 1500) { return $true }
      $d = $todo.Pop(); if ([IO.File]::Exists((Join-Path $d $name))) { return $true }
      try { foreach ($sd in [IO.Directory]::EnumerateDirectories($d)) { if (@('.git', 'node_modules', '.venv', '__pycache__') -notcontains [IO.Path]::GetFileName($sd) -and $sd -ine "$base\copies") { $todo.Push($sd) } } } catch {}
    }
    return $false
  }

  # A command as its parts (split at ; | & and new lines), each a list of words without their quotes; a word starts with a mark: q = quoted.
  # Pieces that touch are one word, as the shell reads them. $null = a quote that doesn't close.
  function Get-CmdParts([string]$c) {
    $parts = New-Object System.Collections.Generic.List[object]; $cur = New-Object System.Collections.Generic.List[string]; $at = 0; $end = -1
    foreach ($m in [regex]::Matches($c, '"([^"]*)"|''([^'']*)''|([;|&\r\n]+)|([^\s;|&"'']+)')) {
      if ($c.Substring($at, $m.Index - $at).Trim()) { return $null }
      $at = $m.Index + $m.Length
      if ($m.Groups[3].Success) { if ($cur.Count) { $parts.Add($cur.ToArray()); $cur = New-Object System.Collections.Generic.List[string] }; $end = -1; continue }
      $v = $m.Groups[1].Value + $m.Groups[2].Value + $m.Groups[4].Value
      if ($m.Index -eq $end) { $cur[$cur.Count - 1] += $v } else { $cur.Add($(if ($m.Groups[4].Success) { 'b' } else { 'q' }) + $v) }
      $end = $at
    }
    if ($c.Substring($at).Trim()) { return $null }
    if ($cur.Count) { $parts.Add($cur.ToArray()) }
    return ,$parts
  }
  # Does this command do nothing but look at files, or copy them into this project? Only plain commands from the list, with nothing worked out
  # on the way: a program, a script, a method, a $( ), a redirect, a variable it can't fill in or an option it doesn't know is a no (audit 12-28).
  # -Make: also takes converting, and whole folders, wherever they go; $script:made then holds what goes where (Test-Untouched).
  function Test-OnlyLooks([string]$c, [switch]$Make) {
    $script:made = New-Object System.Collections.Generic.List[object]
    $c = [regex]::Replace($c, '(?<=\s)\d?>\s*(&\d|/dev/null|\$null)(?=[\s;|&]|$)', ' ')
    if ($tool -ne 'PowerShell' -and $c -match '\\["'']') { return $false }
    foreach ($m in [regex]::Matches($c, '"([^"]*)"|''([^'']*)''')) { if ($m.Groups[1].Value -match '[$`]' -or $m.Value -match '[\r\n]') { return $false } }
    if ([regex]::Replace($c, '"[^"]*"|''[^'']*''', '""') -match '[`{}()<>@]|::|\$(?!\w+\s*=)') { return $false }
    foreach ($b in $bases) { if (-not (Test-Under $b $cwd)) { return $false } }   # it goes to work in another folder
    $parts = Get-CmdParts $c; if ($null -eq $parts) { return $false }
    foreach ($ws in $parts) {
      $w = @($ws)
      for ($i = 0; $i -lt $w.Count; $i++) { if ($w[$i].StartsWith('b#')) { $w = @($w | Select-Object -First $i); break } }   # the rest is a comment
      if (-not $w.Count) { continue }
      # $p = "C:\..." or P="C:\..." on its own only gives a name to something.
      if ($w[0] -match '^b\$?\w+=$|^b\w+=.' ) { if ($w.Count -gt 1) { return $false }; continue }
      if ($w[0] -match '^b\$\w+=.') { if ($w.Count -gt 1) { return $false }; continue }
      if ($w[0] -match '^b\$\w+$' -and $w.Count -gt 2 -and $w[1] -ceq 'b=') { $w = @($w | Select-Object -Skip 2); if ($w.Count -eq 1 -and $w[0][0] -ceq 'q') { continue } }
      if ($w[0][0] -cne 'b') { return $false }
      $verb = $w[0].Substring(1); $rest = @($w | Select-Object -Skip 1 | ForEach-Object { $_.Substring(1) })
      $conv = $Make -and $verb -match '(?i)^(pandoc|magick|ffmpeg|qpdf)(\.exe)?$'
      if (@($rest | Where-Object { ($_ -match '^--?(pre|output|out-?file|tostream)' -and -not $conv) -or $_.Contains('$') }).Count) { return $false }
      if ($conv) {
        # Only when it's plain where the result goes: after -o, else the last word, and that is a file name.
        if (@($rest | Where-Object { $_ -match '(?i)^(--?replace-input|--?in-?place|-write|[-+]write|--extract-media.*|--log.*|.*filter.*|--split.*|mogrify|conjure|import|stream|-script|-o.+)$' }).Count) { return $false }
        $to = $null; $pos = New-Object System.Collections.Generic.List[string]
        for ($i = 0; $i -lt $rest.Count; $i++) { if ($verb -match '(?i)^pandoc' -and $rest[$i] -match '^(-o|--output)$') { $i++; if ($i -lt $rest.Count) { $to = $rest[$i] } } elseif ($verb -match '(?i)^pandoc' -and $rest[$i] -match '^--output=(.+)$') { $to = $Matches[1] } else { $pos.Add($rest[$i]) } }
        if ($null -eq $to -and $verb -notmatch '(?i)^pandoc' -and $pos.Count -gt 1) { $to = $pos[$pos.Count - 1] }
        if (-not $to -or $to -notmatch '^[^-].*\.\w{2,5}$' -or $to -match '[*?~%,]|^\w{2,}:') { return $false }
        $outs = @($to); if ($verb -match '(?i)^ffmpeg') { for ($i = 1; $i -lt $pos.Count; $i++) { if ($pos[$i] -match '^[^-].*\.\w{2,5}$' -and $pos[$i - 1] -ne '-i') { $outs += $pos[$i] } } }   # it can make several at once
        foreach ($x in $outs) { $tt = @($bases | ForEach-Object { Get-Full $x $_ } | Where-Object { $_ }); if ($tt.Count -ne $bases.Count) { return $false }; $script:made.Add(@{ From = @(); To = $tt }) }
        continue
      }
      if ($verb -match '(?i)^(Copy-Item|cp|copy|cpi)$') {
        $pos = New-Object System.Collections.Generic.List[string]; $to = $null; $from = New-Object System.Collections.Generic.List[string]
        for ($i = 0; $i -lt $rest.Count; $i++) {
          $x = $rest[$i]
          if ($x -match '(?i)^-Dest\w*$') { $i++; if ($i -ge $rest.Count) { return $false }; $to = $rest[$i]; continue }
          if ($x -match '(?i)^-(ErrorAction|EA|ErrorVariable|EV|WarningAction|WA|InformationAction)$') { $i++; continue }
          if ($Make -and $x -match '(?i)^-(Filter|Include|Exclude)$') { $i++; continue }
          if ($x -match '(?i)^-(Literal)?Path$') { $i++; if ($i -ge $rest.Count) { return $false }; $from.Add($rest[$i]); continue }
          if ($x -match '(?i)^(-Force|-Verbose|-PassThru|-[fnvpiu]+|--no-clobber|--preserve|--|/[yv]|-(ErrorAction|EA|WarningAction|WA|Force|Verbose|Confirm):\S+)$') { continue }
          if ($Make -and $x -match '^(-[rRafnvpiu]+|(?i)-Recurse|-Container|--recursive|--archive|--force|--verbose)$') { continue }
          if ($x -match '^-|^/\w$') { return $false }
          $pos.Add($x)
        }
        if ($null -eq $to) { if ($pos.Count -and $pos.Count + $from.Count -gt 1) { $to = $pos[$pos.Count - 1]; $pos.RemoveAt($pos.Count - 1) } else { $to = '.' } }
        foreach ($x in $pos) { $from.Add($x) }
        if (-not $from.Count) { return $false }
        # Where it goes: inside this project, wherever the command may be working, and not where settings live.
        if (-not $to -or $to -match '[*?~%,]' -or $to -match '^[\\/]{2}') { return $false }
        if ($Make) {
          if (@($from | Where-Object { $_ -match '[,~%]|[*?].*[\\/]' }).Count) { return $false }
          $tt = @($bases | ForEach-Object { Get-Full $to $_ } | Where-Object { $_ }); if ($tt.Count -ne $bases.Count) { return $false }
          foreach ($x in $from) { foreach ($b in $bases) {
            $s1 = Get-Full ($x -replace '[\\/]?[^\\/]*[*?][^\\/]*$', '\.') $b; if ($x -match '^[^\\/]*[*?][^\\/]*$') { $s1 = $b }; if (-not $s1) { return $false }
            foreach ($e in $script:made) { foreach ($t in $e.To) { if ((Test-Under $s1 $t) -or (Test-Under $t $s1) -or $s1.TrimEnd('\') -ieq $t.TrimEnd('\')) { return $false } } }
          } }
          $script:made.Add(@{ From = @($from); To = $tt }); continue
        }
        foreach ($b in $bases) { $t = Get-Full $to $b; if (-not (Test-Under $t $cwd) -or (Test-Under $t (Join-Path $cwd '.claude')) -or (Test-Under $t (Join-Path $cwd '.git'))) { return $false } }
        continue
      }
      if ($verb -match '(?i)^pdftotext$') { if ($rest.Count -lt 2 -or $rest[$rest.Count - 1] -cne '-') { return $false }; continue }   # "-" = only shown, not written
      if ($verb -match '(?i)^New-Item$') { if (($rest -join ' ') -notmatch '(?i)-(Item)?Type\s+Directory\b') { return $false }; continue }
      if ($verb -match '(?i)^(cd|Set-Location)$') { if (-not $rest.Count -or $rest[0] -match '^[-+~]') { return $false }; continue }
      if ($verb -notmatch '(?i)^(Get-Content|gc|cat|type|head|tail|Select-String|sls|grep|rg|findstr|wc|file|stat|Get-Item|gi|Get-ChildItem|gci|ls|dir|Test-Path|Get-FileHash|Import-Csv|Measure-Object|Select-Object|Sort-Object|Format-(Table|List|Wide|Hex)|Out-String|Out-Null|ConvertFrom-(Json|Csv)|echo|Write-Output|Write-Host|mkdir)$') { return $false }
    }
    return $true
  }
  # A plain command that only looks, copies or converts changes nothing but what stands where it puts something. Is this file one of those?
  # Everything it only copies FROM stays as it is (audit 12-29: putting an original photo on the website asked). $plain = Test-OnlyLooks -Make.
  function Test-Untouched([string]$f) {
    if (-not $plain) { return $false }
    $f = $f.TrimEnd('\')
    foreach ($c in $made) {
      foreach ($t in $c.To) {
        $t = $t.TrimEnd('\'); if ($f -ieq $t) { return $false }
        if (-not (Test-Under $f $t)) { continue }
        $rel = $f.Substring($t.Length + 1)
        foreach ($s in $c.From) {
          $s = $s.Replace('/', '\').TrimEnd('\'); $leaf = ($s -split '\\')[-1]
          if ($rel -ieq $leaf) { return $false }
          $dir = $s; if ($leaf -match '[*?]' -or $leaf -eq '.') { $dir = $s.Substring(0, $s.Length - $leaf.Length).TrimEnd('\'); if (-not $dir) { $dir = '.' } }
          foreach ($b in $bases) {
            $d = Get-Full $dir $b; if (-not $d -or -not [IO.Directory]::Exists($d)) { continue }
            if ((Test-Path -LiteralPath (Join-Path $d $rel)) -or ($rel.StartsWith($leaf + '\', [StringComparison]::OrdinalIgnoreCase) -and (Test-Path -LiteralPath (Join-Path $d $rel.Substring($leaf.Length + 1))))) { return $false }
          }
        }
      }
    }
    return $true
  }

  # The owner's originals: rows in SOURCES.md whose notes say "original".
  $originals = @()
  $src = Join-Path $base 'SOURCES.md'
  if (Test-Path -LiteralPath $src) {
    foreach ($line in [IO.File]::ReadAllLines($src, [Text.Encoding]::UTF8)) {
      if ($line -match '^\|' -and $line -match '(?i)original') {
        $cells = $line.Split('|')
        if ($cells.Count -ge 3) {
          $where = $cells[2].Trim().Trim('`')
          if ($where -and $where -notmatch '^\{' -and $where -notmatch '^-+$') { $g = Get-Full $where $cwd; if ($g) { $originals += $g } }
        }
      }
    }
  }
  function Test-Original([string]$full) {
    foreach ($o in $originals) { if ($o -and ((Test-Under $full $o) -or ($full -ieq $o))) { return $true } }
    return $false
  }
  # Rule 7: decisions, ruled-out ideas, the start page and saved processes.
  $switchFiles = @((Join-Path $cwd '.claude\settings.local.json'), (Join-Path $cwd '.claude\settings.json'))   # they keep BotBoard on here
  function Test-Guarded([string]$full) {
    if ($switchFiles -contains $full) { return $true }
    if (-not (Test-Under $full $base)) { return $false }
    # Still exactly the blank page the add-on came with: nothing of the owner's in it yet, so a setup finished in a second
    # chat isn't asked about every page it fills in (tryout check, 12-21).
    $blank = Join-Path (Split-Path $PSScriptRoot) ('skills\setup\templates\home_base\' + $full.Substring($base.TrimEnd('\').Length).TrimStart('\'))
    if ((Test-Path -LiteralPath $full -PathType Leaf) -and (Test-Path -LiteralPath $blank -PathType Leaf)) {
      if ([IO.File]::ReadAllText($full) -ceq [IO.File]::ReadAllText($blank)) { return $false }
    }
    if (@('DECISIONS.md', 'RULED_OUT.md', 'START_PAGE.md') -contains [IO.Path]::GetFileName($full)) { return $true }
    return (Test-Under $full (Join-Path $base 'How we do things'))
  }

  function Get-Guarded([string]$full) {
    switch ([IO.Path]::GetFileName($full)) {
      'DECISIONS.md'  { return 'a decision already on your Bot Board (DECISIONS.md)' }
      'RULED_OUT.md'  { return 'your list of dropped ideas (RULED_OUT.md)' }
      'START_PAGE.md' { return "your Bot Board's start page (START_PAGE.md)" }
      { $_ -like 'settings*.json' } { return "this project's Claude settings, which keep BotBoard on" }
      default         { return "a saved process ($(Get-Short $full))" }
    }
  }

  # What a file tool would take away from one of those pages: @() = nothing, $null = can't tell (then it asks).
  function Get-ToolLoss([string]$full) {
    if ($switchFiles -contains $full) { return $null }
    try {
      $o1 = (Read-NvText $full).Replace("`r`n", "`n"); $n1 = $o1; $rel = $full.Substring($base.TrimEnd('\').Length + 1)
      if ($tool -eq 'Write') { if ($ti.content -isnot [string]) { return $null }; $n1 = [string]$ti.content }
      else {
        $eds = @(if ($tool -eq 'MultiEdit') { $ti.edits } else { $ti }); if (-not $eds.Count) { return $null }
        foreach ($e in $eds) {
          $a1 = ([string]$e.old_string).Replace("`r`n", "`n"); $b1 = ([string]$e.new_string).Replace("`r`n", "`n")
          $i1 = $(if ($a1) { $n1.IndexOf($a1, [StringComparison]::Ordinal) } else { -1 }); if ($i1 -lt 0) { return $null }
          if ($e.replace_all) { $n1 = $n1.Replace($a1, $b1) } else { $n1 = $n1.Substring(0, $i1) + $b1 + $n1.Substring($i1 + $a1.Length) }
        }
      }
      $script:afterMark = Get-TextMark $n1
      $l1 = @(Get-PageLoss $rel $o1 $n1 (Get-BlankPage $rel))
      if (-not $l1.Count) { $l1 = @(Get-UnsaidChange $o1 $n1) }
      return ,$l1
    } catch { return $null }
  }
  # A new entry that replaces or reopens an older decision is a change (bench 2e, 12-20), unless it quotes words the owner typed in this chat:
  # then they just said so, and asking again is noise (12-29).
  $replRx = '(?i)(?:\b|(?<=[\\`]n))(?:replaces\b|replacing\b[^.\n]{0,40}(\b(decision|entry|rule|choice|earlier|previous|old)\b|\b(that|this|first|last) one\b|\b(20\d\d-)?\d\d-\d\d\b|\bwhat (we|you|i|was)\b)|supersed|reopen|overrid)'
  # Says this text that it replaces an older entry? "Replacing the budget of 5000" does when there is an entry about the budget.
  function Test-Replaces([string]$add, [string]$page) {
    if ($add -match $replRx) { return $true }
    $hw = $null
    foreach ($m in [regex]::Matches($add, '(?i)(?:\b|(?<=[\\`]n))replacing\b([^\n]{0,60})')) {
      if ($null -eq $hw) { $hw = @{}; foreach ($h in [regex]::Matches($page, '(?m)^##+ (.+)$')) { foreach ($w in [regex]::Matches($h.Groups[1].Value.ToLowerInvariant(), '[^\W\d_]{4,}')) { $hw[$w.Value] = 1 } } }
      foreach ($w in [regex]::Matches($m.Groups[1].Value.ToLowerInvariant(), '[^\W\d_]{4,}')) { if ($hw.ContainsKey($w.Value)) { return $true } }
      foreach ($w in [regex]::Matches($m.Groups[1].Value, '\d{3,}')) { if ($page -match ('(?<!\d)' + $w.Value + '(?!\d)')) { return $true } }
    }
    return $false
  }
  function Get-UnsaidChange([string]$o1, [string]$n1) {
    $said = @()
    $had = @{}; foreach ($l in $o1.Split("`n")) { $had[$l.Trim()] = 1 }
    $add = (@($n1.Split("`n") | Where-Object { $_.Trim() -and -not $had.ContainsKey($_.Trim()) }) -join "`n")
    if (-not (Test-Replaces $add $o1)) { return @() }
    $sd = ''; try { $sf = Get-ChatFile 'said' ([string]$in.session_id); if ($sf -and [IO.File]::Exists($sf)) { $sr = Read-NvText $sf; $said = @($sr -split '[|\n]' | ForEach-Object { $_.Trim() }); $sd = ' ' + ($sr -replace '[|\s]+', ' ') + ' ' } } catch {}
    foreach ($m in [regex]::Matches($add, '["\u201C]([^"\u201C\u201D\n]{2,})["\u201D]')) { $q = Get-PlainWords $m.Groups[1].Value; if ($q -and (($q.Split(' ').Count -ge 3 -and $sd.Contains(" $q ")) -or $said -contains $q)) { return @() } }   # two words from any sentence prove nothing
    $h1 = [regex]::Match($add, '(?m)^## (.+)$'); return @($(if ($h1.Success) { $h1.Groups[1].Value.Trim() } else { 'a new entry that replaces an older one' }))
  }

  # Other tools that run a typed command: the app's own terminal, and shells from connected apps (audit 12-21).
  $isShellTool = ($tool -like 'mcp__*') -and ($ti.command -is [string]) -and (($tool -split '__')[-1] -match '(?i)(terminal|shell|command|bash|powershell|exec)')
  $fileTools = @('Write', 'Edit', 'MultiEdit', 'NotebookEdit')
  $readTools = @('Read', 'Glob', 'Grep')

  if ($fileTools -contains $tool -or $readTools -contains $tool) {
    $p = [string]$ti.file_path
    if (-not $p) { $p = [string]$ti.notebook_path }
    if (-not $p) { $p = [string]$ti.path }
    if ($p) {
      $full = Get-Full $p $work
      if ((Test-Outside $full -Writes:($fileTools -contains $tool)) -and -not ($readTools -contains $tool -and (Test-NamedByOwner $full))) { $why1 = "This $(if ($fileTools -contains $tool) { 'changes' } else { 'reads' }) something outside your project folder: $full."
        if ($full -match $hideRx) { $reasons.Add($why1); $hideHit.Add($why1) }
        elseif ($fileTools -contains $tool -and @($homes | Where-Object { Test-Under $full (Join-Path $_ 'addon') }).Count) { if (Test-AskedUpdate) { Add-Soft $why1 } else { $reasons.Add("$why1 It's part of BotBoard itself.") } }
        elseif ($fileTools -contains $tool -and [IO.File]::Exists($full)) { $reasons.Add($why1) }   # what's already there; something new, or only reading, doesn't ask
        else { Add-Soft $why1 } }
      if ($fileTools -contains $tool -and $full) {
        if (Test-Original $full) { $changes = $true; $reasons.Add("This changes one of your originals: $(Get-Short $full).") }
        if ((Test-Guarded $full) -and (Test-Path -LiteralPath $full)) {
          $lost = Get-ToolLoss $full
          if ($null -eq $lost -or $lost.Count) {
            $changes = $true; $hard1 = $careful -or $switchFiles -contains $full; if ($hard1) { $askedPages.Add($full) }
            $why2 = "This changes $(Get-Guarded $full)$(if ($lost.Count) { ': "' + $lost[0] + '"' + $(if ($lost.Count -gt 1) { " and $($lost.Count - 1) more" }) })."
            if ($hard1) { $reasons.Add($why2) } else { $noted.Add($why2) }
          }
        }
        if ((Test-Path -LiteralPath $full -PathType Leaf) -and (Test-Keepable $full)) { $toCopy.Add($full) }
        # Outside the project too, as its name is known here (01-01). Never what looks like a key or password: its copy would land in the project.
        elseif ($quiet -and [IO.File]::Exists($full) -and $full -notmatch $hideRx -and (Test-Outside $full -Writes) -and (New-Object IO.FileInfo $full).Length -le 100MB) { $toCopy.Add($full) }
        elseif ((Test-Under $full $cwd) -and -not (Test-Path -LiteralPath $full)) {
          # A new file: no copy needed, but log it so the next chat can tell a note is missing (D27 fix 4).
          Write-Log ("new file: " + $full.Substring($cwd.TrimEnd('\').Length).TrimStart('\'))
        }
      }
    }
  }
  elseif ($tool -eq 'Bash' -or $tool -eq 'PowerShell' -or $isShellTool) {
    $cmd = [string]$ti.command
    $cmd = [regex]::Replace($cmd, '(?im)(?<=^|[;&|({\n])(\s*)(cd|chdir)(?=\.\.|[\\/])', '$1$2 ')   # cd.. and cd\ mean the same as with a space
    if ($isShellTool -and $ti.cwd) { $tw = Get-Full ([string]$ti.cwd) $work; if ($tw) { $work = $tw } }   # the app's terminal can start elsewhere
    # Comments go first: with an apostrophe in two of them (don't ... it's), everything in between looked like quoted text (review 12-29).
    # Not when it carries a text of its own (<<EOF, @'...'@) or quotes within quotes ("$(...)"): there a # can be just text.
    if ($cmd.Contains('#') -and $cmd -notmatch '<<|@[''"]|"[^"\r\n]*\$\(') {
      $cmd = [regex]::Replace($cmd, $(if ($tool -eq 'Bash') { '\\.|"(?:[^"\\]|\\.)*"|''[^'']*''|(?<![^\s;|&(])#[^\r\n]*' } else { '`.|<#.*?#>|"(?:[^"`]|`.|"")*"|''(?:[^'']|'''')*''|(?<![^\s;|&({])#[^\r\n]*' }), { param($m) if ($m.Value[0] -eq '#' -or $m.Value.StartsWith('<#')) { ' ' } else { $m.Value } }, [Text.RegularExpressions.RegexOptions]::Singleline)
    }
    # Fill in $env:X, ${env:X}, %X% and $HOME, so "$env:USERPROFILE\Desktop" is seen for what it is.
    $cmdX = [regex]::Replace($cmd, '(?i)\$\{?env:([a-z_][a-z0-9_]*)\}?|%([a-z_][a-z0-9_]*)%|\$HOME\b|\$\{HOME\}', {
      param($m)
      $n = if ($m.Groups[1].Success) { $m.Groups[1].Value } elseif ($m.Groups[2].Success) { $m.Groups[2].Value } else { 'USERPROFILE' }
      $v = [Environment]::GetEnvironmentVariable($n); if ($v) { $v } else { $m.Value }
    })
    # Bash's own temporary folder (T=$(mktemp -d)): somewhere new under the temporary folder.
    if ($tool -ne 'PowerShell' -and $env:TEMP) { $cmdX = [regex]::Replace($cmdX, '=(["'']?)\$\(mktemp(\s+-d)?\)\1(?=\s*(?:[;&\r\n]|$))', { param($m) '="' + $env:TEMP.Replace('\', '/') + '/mktemp.new"' }) }
    # Fill in simple names the command sets itself ($p = "C:\..."; Remove-Item "$p\x.txt"), so the files it names are
    # seen, copied and shown (audit 12-21). A name set twice, or from a calculation, is left alone.
    $vars = @{}; $twice = @{}; $plainSet = @{}
    foreach ($m in [regex]::Matches($cmdX, '(?:^|[;{\n&|])\s*(?:\$([A-Za-z_]\w*)\s*=\s*|([A-Za-z_]\w*)=)(?:"([^"\r\n]*)"|''([^''\r\n]*)''|([^\s;&|"''$(@,]+))(?=[ \t]*(?:[;&|\r\n})]|$))')) {
      $vn = $m.Groups[1].Value + $m.Groups[2].Value
      $vv = $m.Groups[3].Value + $m.Groups[4].Value + $m.Groups[5].Value
      if ($m.Groups[3].Success) { foreach ($k in @($vars.Keys)) { $vv = [regex]::Replace($vv, '(?i)\$\{?' + $k + '\b\}?', $vars[$k].Replace('$', '$$')) } }
      $plainSet[$vn] = 1 + [int]$plainSet[$vn]
      if ($vars.ContainsKey($vn) -and $vars[$vn] -ne $vv) { $twice[$vn] = 1 }
      if (-not $vv -or $vv.Contains('$')) { $twice[$vn] = 1 }
      $vars[$vn] = $vv
    }
    # Set in any other way too (a list, a sum, a loop, read into)? Then what it holds isn't known (review 12-31: only the first name of a list counted).
    foreach ($k in @($vars.Keys)) {
      $all1 = [regex]::Matches($cmdX, '(?i)(?<![\w$.{-])\$?' + $k + '\s*(?:,\s*\$\w+\s*)*(?:[-+*/%?]|\?\?)?=(?!=)|(?:,\s*)\$' + $k + '\s*=(?!=)|\b(?:for|foreach)\s*\(?\s*\$?' + $k + '\s+in\b|\bread\b[^;|&\r\n]*\s' + $k + '\b|(?:Variable|\bsv|\bset)\s+(?:-Name\s+)?["'']?' + $k + '\b').Count
      if ($all1 -ne [int]$plainSet[$k]) { $twice[$k] = 1 }
      if ($tool -ne 'PowerShell' -and $vars[$k] -match '[\s*?\[]' -and [regex]::Replace($cmdX, '"(?:[^"\\]|\\.)*"|''[^'']*''', ' ') -match ('\$\{?' + $k + '\b')) { $twice[$k] = 1 }   # without quotes the shell cuts it at each space
    }
    foreach ($k in @($twice.Keys)) { $vars.Remove($k) }
    if ($vars.Count) {
      $cmdX = [regex]::Replace($cmdX, '"[^"]*"|''[^'']*''|\$(?:\{(?<n>[A-Za-z_]\w*)\}|(?<n>[A-Za-z_]\w*))(?![\w\[])(?!\s*=(?!=))(?<r>[\\/][^\s;|&)"'']*)?', {
        param($m)
        if ($m.Value.StartsWith('"')) {
          return [regex]::Replace($m.Value, '\$(?:\{([A-Za-z_]\w*)\}|([A-Za-z_]\w*))', { param($v) $v1 = $v.Groups[1].Value + $v.Groups[2].Value; if ($vars.ContainsKey($v1)) { $vars[$v1] } else { $v.Value } })
        }
        if ($m.Groups['n'].Success -and $vars.ContainsKey($m.Groups['n'].Value)) { return '"' + $vars[$m.Groups['n'].Value] + $m.Groups['r'].Value + '"' }
        return $m.Value
      })
    }
    $quoted = @([regex]::Matches($cmdX, '"([^"]*)"|''([^'']*)''') | ForEach-Object { if ($_.Groups[1].Success) { $_.Groups[1].Value } else { $_.Groups[2].Value } })
    $bare = [regex]::Replace($cmdX, '"[^"]*"|''[^'']*''', ' "" ')   # the command with quoted text taken out

    # $code = what the command DOES, without the text it only carries: a note that mentions "rm" deletes nothing
    # (audit 12-21, item 16). Quoted text counts when it is handed to something that runs it (powershell -Command "...").
    # If the quotes don't add up, everything counts: better one ask too many.
    $src1 = [regex]::Replace($cmdX, '(`|\\)\r?\n', ' ')   # a command carried over to the next line
    $runs = '(?im)(\b(powershell|pwsh|bash|sh|zsh|cmd|wsl)(\.exe)?\b[^\n;|]*\s(-\w*c|-Command|//?[ck])(?=\s|$|"|'')|\b(python[\d.]*|py|node|perl|ruby|php|deno|bun)(\.exe)?\b[^\n;|]*\s(-c|-e|-r|-pe|-ne|--eval|eval)(?=\s|$|"|'')|\b(iex|Invoke-Expression|eval|xargs|ssh|Start-Process|Start-Job)\b|\[scriptblock\]::Create|\|\s*(python[\d.]*|py|bash|sh|powershell|pwsh|node)(\.exe)?\b)'
    $carried = New-Object System.Collections.Generic.List[string]; $always = New-Object System.Collections.Generic.List[string]
    $herelive = New-Object System.Collections.Generic.List[string]   # text in which $( ) still runs
    $src1 = [regex]::Replace($src1, '(?s)@''\r?\n(.*?)\r?\n''@|@"\r?\n(.*?)\r?\n"@', { param($m) $carried.Add($m.Groups[1].Value + $m.Groups[2].Value); if ($m.Groups[2].Success) { $herelive.Add($m.Groups[2].Value) }; '""' })
    $src1 = [regex]::Replace($src1, '(?ms)^([^\n]*?)<<-?\s*([''"]?)(\w+)\2([^\n]*)\n(.*?)^\s*\3\s*?$', {
      param($m)
      if (-not $m.Groups[2].Value) { $herelive.Add($m.Groups[5].Value) }
      # Text for a file (cat/tee) is only carried; text for python, bash and the like is run.
      if ($m.Groups[1].Value -match '(?i)\b(cat|tee)\b[^|;]*$' -and $m.Groups[4].Value -notmatch '\|') { $carried.Add($m.Groups[5].Value) } else { $always.Add($m.Groups[5].Value) }
      $m.Groups[1].Value + ' ' + $m.Groups[4].Value + "`n"
    })
    $src1 = [regex]::Replace($src1, '&\s*(?:"([^"\r\n]+)"|''([^''\r\n]+)'')', { param($m) '& ' + ([IO.Path]::GetFileNameWithoutExtension((($m.Groups[1].Value + $m.Groups[2].Value) -replace '[<>|*?]', ''))) })   # & "C:\...\git.exe" push
    $qrx = if ($tool -eq 'Bash') { '"((?:[^"\\]|\\.)*)"|''([^'']*)''' } else { '"((?:[^"`]|`.|"")*)"|''((?:[^'']|'''')*)''' }
    $code = [regex]::Replace($src1, "(?s)$qrx", {
      param($m)
      $v = $m.Groups[1].Value + $m.Groups[2].Value
      if ($v -match '^(?i)(POST|PUT|PATCH|DELETE)$') { return $v }
      $carried.Add($v); return '""'
    })
    # What stands in $( ) runs, also inside "double quotes" and in text for a file: echo "done $(rm notes.txt)" deletes (audit 12-28).
    # Inside 'single quotes' it's only text.
    $subs = New-Object System.Collections.Generic.List[string]
    $live = [regex]::Replace($src1, "(?s)$qrx", { param($m) if ($m.Value[0] -eq "'") { "''" } else { $m.Value } }) + "`n" + ($herelive -join "`n")
    for ($k = $live.IndexOf('$('); $k -ge 0; $k = $live.IndexOf('$(', $k + 2)) {
      if ($k -gt 0 -and $live[$k - 1] -eq $(if ($tool -eq 'PowerShell') { '`' } else { '\' })) { continue }   # \$( is only text
      $dep = 0; $e1 = $live.Length; for ($n1 = $k + 1; $n1 -ge 0; $n1 = $live.IndexOfAny([char[]]'()', $n1 + 1)) { if ($live[$n1] -eq '(') { $dep++ } elseif (--$dep -eq 0) { $e1 = $n1; break } }
      $subs.Add($live.Substring($k + 2, $e1 - $k - 2)); if ($subs.Count -gt 50) { break }
    }
    if ($tool -eq 'Bash') { foreach ($m in [regex]::Matches($live, '(?<!\\)`([^`]+)`')) { $subs.Add($m.Groups[1].Value) } }
    if (($code -replace '""', '') -match '["'']') { $code = $cmdX }
    elseif ($code -match $runs) { $code += "`n" + ($carried -join "`n") }
    $shellText = $code; $copyRx = '(?im)(?:^|[;&|(\n{])\s*(?:copy|move|ren|xcopy|robocopy|cpi|mi|rni|sc|ac|install|dd|pdftotext)(?:\.exe)?\s'   # what the shell itself runs, without the text it hands to something else
    foreach ($a in $always) { $code += "`n" + $a }
    # Their own quoted words are only carried, as above; when their quotes don't add up, everything counts.
    foreach ($a in $subs) { $a1 = [regex]::Replace($a, "(?s)$qrx", { param($m) $v = $m.Groups[1].Value + $m.Groups[2].Value; if ($v -match '^(?i)(POST|PUT|PATCH|DELETE)$') { $v } else { '""' } }); $code += "`n" + $(if (($a1 -replace '""', '') -match '["'']') { $a } else { $a1 }) }

    # 1 Delete. Short verbs (rm, del, rd, erase, ri) only where a command starts, never inside quotes.
    $at0 = '(?im)(?:^|[;&|(\n{]|\s-exec(?:dir)?\s|\bcmd(?:\.exe)?\s+//?[ck]|\bxargs(?:\s+-(?:[IdnPsLEa]\s+\S+|\S+))*|\b(?:then|do|else|if|elif|while|until)\s|!\s)\s*["'']?(?:(?:sudo|command|nohup|env|time|exec|npx|bunx|(?:pnpm|yarn)\s+dlx|\w+=[^\s;|&]*)(?:\s+(?:-y|--yes))?\s+)*\\?(?:/(?:usr/)?bin/)?'
    $delShort = $at0 + '(rm|del|rmdir|rd|erase|ri|unlink|rimraf|shred|trash)(?=[\s;|&)"'']|$)'
    $git = '\bgit(?:\.exe)?\b[^;|&\n]*?\s'
    $delLong = '(?i)(\bRemove-Item\b|\bClear-Content\b|\bClear-RecycleBin\b|\bClear-Disk\b|\bFormat-Volume\b|\bRemove-Partition\b|' + $git + '(clean|rm|branch\s+[^;|&\n]*-D)(?=\s|$)|' +
      '\[(System\.)?IO\.(File|Directory)\]::Delete|\.Delete\(|FileSystem\]::Delete(File|Directory)|\brmtree\b|\bos\.(remove|unlink|rmdir|removedirs)\b|\.(unlink|rmdir)\(|\bsend2trash\b|' +
      '\bfs(\.promises)?\.(rm|rmSync|unlink|unlinkSync|rmdir|rmdirSync)\b|\b(rmSync|unlinkSync)\(|\bfind\b[^|;\n]*\s-delete\b|\brobocopy\b[^|;\n]*\s/(mir|purge|mov|move)\b|\brsync\b[^|;\n]*\s--(delete|remove-source)|\btruncate\b[^|;\n]*\s(-s|--size))'
    $isDelete = ($code -match $delShort) -or ($code -match $delLong)
    # Going back to an older version of a file throws away what was changed since.
    $undoRx = '(?i)' + $git + '(restore(?=\s|$)(?![^;|&\n]*--staged(?![^;|&\n]*--worktree))|checkout(\s[^;|&\n]*)?\s(--|-f|--force|\.)(?=\s|$|;)|switch\s[^;|&\n]*(\s?-f|--force|--discard-changes)(?=\s|$)|reset\s[^;|&\n]*--hard|stash\s+(drop|clear))'
    $isUndo = $code -match $undoRx
    # Folders the command may be working in: where the chat is, then each folder it changes to.
    $bases = New-Object System.Collections.Generic.List[string]; $bases.Add($work)
    foreach ($m in [regex]::Matches($cmdX, '(?im)(?:^|[;&|(\n{])\s*(?:cd|chdir|pushd|sl|Set-Location|Push-Location)(?:\s+/d)?(?:\s+-(?:Literal)?Path)?\s+(?:"([^"]+)"|''([^'']+)''|([^\s;&|)]+))')) {
      $to = Get-Full ($m.Groups[1].Value + $m.Groups[2].Value + $m.Groups[3].Value) $bases[0]
      if ($to) { $bases.Insert(0, $to) }
    }
    function Find-Named([string]$tk) {   # the file or folder a word names, or $null
      if ($tk.Length -gt 400 -or $tk -match '[*?<>|"]') { return $null }
      if ($tk -match '^(\\\\|//)\w' -and -not (Test-Under (Get-Full $tk $work) $cwd)) { return $null }   # another computer: asking the network can hang
      foreach ($bd in $bases) { $f = Get-Full $tk $bd; if ($f -and ([IO.File]::Exists($f) -or [IO.Directory]::Exists($f))) { return $f } }
      return $null
    }
    # Files a command reaches without naming them (review 12-24: a name changed "in every chapter" was neither asked about nor
    # copied): wildcards (Drafts/*.txt), names it works out as it goes (ch$i.txt), and every file in a folder it goes through.
    $keepMax = 200; $keepMaxBytes = 200MB
    $script:walked = 0; $script:walkFull = $false; $walkClock = [Diagnostics.Stopwatch]::StartNew(); $script:walkMax = 4000; $net = $null
    $skipDirs = @('.git', 'node_modules', '.venv', '__pycache__')
    function Find-Files([string]$root, [string]$leaf, [bool]$deep) {
      $got = New-Object System.Collections.Generic.List[string]
      if (-not $root -or -not (Test-Under $root $cwd) -or -not [IO.Directory]::Exists($root)) { return ,$got }
      $leaf = $leaf.Replace('[', '`['); $todo = New-Object System.Collections.Generic.Stack[string]; $todo.Push($root)
      while ($todo.Count) {
        if ($script:walked -gt 20000 -or $walkClock.ElapsedMilliseconds -gt $script:walkMax) { $script:walkFull = $true; break }
        $d = $todo.Pop()
        try { foreach ($f in [IO.Directory]::EnumerateFiles($d)) { $script:walked++; if ([IO.Path]::GetFileName($f) -like $leaf) { $got.Add($f) } } } catch {}
        if ($deep) { try { foreach ($sd in [IO.Directory]::EnumerateDirectories($d)) { if ($skipDirs -notcontains [IO.Path]::GetFileName($sd) -and $sd -ine "$base\copies" -and $sd -ine "$base\deleted" -and $sd -ine "$base\saved_chats") { $todo.Push($sd) } } } catch {} }
      }
      return ,$got
    }
    # $all: with no wildcard anywhere, take every file in the folders it names (or in the folder it works in).
    function Expand-Words([string[]]$words, [bool]$deep, [bool]$all) {
      $got = New-Object System.Collections.Generic.HashSet[string] ([StringComparer]::OrdinalIgnoreCase); $wild = $false
      $words = @($words | Where-Object { $_ -and $_.Length -le 400 } | Select-Object -Unique -First 200)
      $named = @(foreach ($w in $words) { if ($w -notmatch '^\.\\?/?$') { $f = Find-Named $w; if ($f -and [IO.Directory]::Exists($f)) { $f } } })
      foreach ($w in $words) {
        $g = [regex]::Replace($w, '\$\([^)]*\)|\$\{?\w+(?:\.\w+)*\}?|\{[^}]*\}|%0?\d*[sd]', '*').Replace('/', '\')
        if ($g -notmatch '[*?]' -or $g -match '[<>|"\r\n]') { continue }
        $sl = $g.LastIndexOf('\', $g.IndexOfAny([char[]]'*?')); $rest = $g.Substring($sl + 1)
        $leaf = $rest.Substring($rest.LastIndexOf('\') + 1); if (-not $leaf) { $leaf = '*' }
        if ($w -notmatch '[*?]' -and $leaf -notmatch '\w') { continue }   # only a variable: says nothing
        $wild = $true; $under = $deep -or $rest.Contains('\')
        if ($sl -ge 0) { foreach ($bd in $bases) { foreach ($f in (Find-Files (Get-Full ($w.Substring(0, $sl + 1)) $bd) $leaf $under)) { [void]$got.Add($f) } } }
        else {
          foreach ($nd in $named) { foreach ($f in (Find-Files $nd $leaf $under)) { [void]$got.Add($f) } }
          foreach ($bd in $bases) { foreach ($f in (Find-Files $bd $leaf ($under -and -not $named.Count))) { [void]$got.Add($f) } }
        }
      }
      if ($all -and -not $wild) { foreach ($nd in $(if ($named.Count) { $named } else { $bases })) { foreach ($f in (Find-Files $nd '*' $deep)) { [void]$got.Add($f) } } }
      $arr = New-Object string[] $got.Count; $got.CopyTo($arr); return ,$arr
    }
    # The command as plain steps, each a list of words: V what it says, At where, Dyn worked out as it runs, Glob with a star in it, Out after a ">".
    # $null when it can't be read for certain.
    function Get-Steps([string]$c) {
      $ps = $tool -eq 'PowerShell'; $steps = New-Object System.Collections.Generic.List[object]; $cur = $null; $word = $null; $at = 0; $redir = ''; $pipe = $false
      $rx = if ($ps) { '(?<sp>[ \t]+|`\r?\n|\s*,\s*)|(?<re>[\d*]?>>?(?:&\d)?|<)|(?<se>&&|\|\||[;|&\r\n{}()])|(?<q>"(?:[^"`]|`.|"")*"|''(?:[^'']|'''')*'')|(?<b>(?:`.|[^\s;|&,(){}"''<>`])+)' }
            else { '(?<sp>[ \t]+|\\\r?\n)|(?<co>(?<![^\s;|&(])#[^\r\n]*)|(?<re>&>>?|\d?>>?(?:&\d)?\|?|<)|(?<se>&&|\|\||[;|&\r\n()]|\{(?=\s)|(?<=[\s;])\})|(?<q>"(?:[^"\\]|\\.)*"|''[^'']*'')|(?<b>(?:\\.|[^\s;|&()"''<>\\])+)' }
      foreach ($m in [regex]::Matches($c, $rx, 'Singleline')) {
        if ($m.Index -ne $at) { return $null }
        $at = $m.Index + $m.Length
        if ($m.Groups['sp'].Success) { $word = $null; if ($m.Value.Contains(',') -and $redir) { return $null }; continue }
        if ($m.Groups['co'].Success) { continue }
        if ($m.Groups['re'].Success) { $word = $null; $redir = $(if ($m.Value -match '&\d') { '' } elseif ($m.Value -eq '<') { '<' } else { '>' }); if ($null -eq $cur) { $cur = @{ W = New-Object System.Collections.Generic.List[object]; Pipe = $pipe; Dyn = $false } }; continue }
        if ($m.Groups['se'].Success) {
          $word = $null; if ($redir) { return $null }
          if ($m.Value -eq '(' -or $m.Value -eq '{') { if ($cur) { $cur.Dyn = $true } }
          if ($cur) { $steps.Add($cur); $cur = $null }; $pipe = $m.Value -eq '|'; continue
        }
        if ($null -eq $cur) { $cur = @{ W = New-Object System.Collections.Generic.List[object]; Pipe = $pipe; Dyn = $false } }
        $v = $m.Value; $q = $m.Groups['q'].Success; $dyn = $false; $glob = $false
        if ($q -and $v[0] -eq "'") { $v = $v.Substring(1, $v.Length - 2); if ($ps) { $v = $v.Replace("''", "'"); $glob = $v -match '[*?\[]' } }
        elseif ($q) { $v = $v.Substring(1, $v.Length - 2); $dyn = $(if ($ps) { $v -match '[$`]' } else { [regex]::Replace($v, '\\.', '') -match '[$`]' }); $glob = $ps -and $v -match '[*?\[]'; if (-not $ps) { $v = [regex]::Replace($v, '\\(["$`\\])', '$1') } }
        else { $dyn = $(if ($ps) { $v -match '[$`@]' } else { [regex]::Replace($v, '\\.', '') -match '[$`]' }); $glob = [regex]::Replace($v, $(if ($ps) { '`.' } else { '\\.' }), '') -match '[*?\[\]{}]'; if (-not $ps) { $v = [regex]::Replace($v, '\\(.)', '$1') } }
        if ($word) { $word.V += $v; $word.Dyn = $word.Dyn -or $dyn; $word.Glob = $word.Glob -or $glob; continue }
        $word = @{ V = $v; Dyn = $dyn; Glob = $glob; Out = $redir; Q = $q; At = $m.Index }; $redir = ''; $cur.W.Add($word)
      }
      if ($at -ne $c.Length -or $redir) { return $null }
      if ($cur) { $steps.Add($cur) }
      return ,$steps
    }
    # The words of a step without what stands before its verb (do, then, sudo); the verb first.
    function Get-Verb($st) {
      $i = 0; while ($i -lt $st.W.Count -and ($st.W[$i].Out -or (-not $st.W[$i].Q -and $st.W[$i].V -match '^(do|then|else|sudo|command|nohup|time)$'))) { $i++ }
      if ($i -ge $st.W.Count) { return ,@() }
      return ,@($st.W | Select-Object -Skip $i | Where-Object { -not $_.Out })
    }
    $steps = $null; try { $steps = Get-Steps $src1 } catch {}
    # A deleting word behind another one (! rm, env X=1 rm, nice rm): a delete too.
    if (-not $isDelete -and $steps) { foreach ($st in $steps) { $w = Get-Verb $st; if ($w.Count -gt 1 -and $w[0].V -match '^(!|env|nice|ionice|exec|builtin|busybox|doas|stdbuf|timeout|setsid|time|sudo|nohup|command|\w+=.*)$' -and @($w | Where-Object { -not $_.Q -and $_.V -match '(?i)^(.*/)?(rm|rmdir|unlink|Remove-Item|ri|del|rd|erase|shred)$' }).Count) { $isDelete = $true } } }
    # Every folder it may be working in. One "cd" right at the start, to a folder that's there: only that one. More of them: each, from each.
    $places = New-Object System.Collections.Generic.List[string]; $places.Add($work); $placeUnk = $null -eq $steps; $cds = 0; $pops = $false
    if ($steps) {
      for ($i = 0; $i -lt $steps.Count; $i++) {
        $w = Get-Verb $steps[$i]; if (-not $w.Count) { continue }
        if ($w[0].V -match '(?i)^(popd|Pop-Location)$') { $pops = $true; continue }
        if ($w[0].V -notmatch '(?i)^(cd|chdir|pushd|sl|Set-Location|Push-Location)$') { continue }
        $cds++; $a = @($w | Select-Object -Skip 1 | Where-Object { $_.V -notmatch '^(-\w+|/d)$' })
        if ($a.Count -ne 1 -or $a[0].Dyn -or $a[0].Glob -or $a[0].V -eq '-' -or $steps[$i].Dyn) { $placeUnk = $true; continue }
        $new = @($places | ForEach-Object { Get-Full $a[0].V $_ -Exact } | Where-Object { $_ })
        if ($i -eq 0 -and $steps[0].W[0].V -eq $w[0].V -and $new.Count -and [IO.Directory]::Exists($new[0]) -and $src1 -notmatch '^\s*\(') { $places.Clear() }
        foreach ($x in $new) { if (-not $places.Contains($x)) { $places.Add($x) } }
        if ($places.Count -gt 60) { $placeUnk = $true; break }
      }
      if ($pops -and -not $places.Contains($work)) { $places.Add($work) }
    }
    foreach ($m in [regex]::Matches($cmdX, '(?i)\bgit(?:\.exe)?\s+-C\s+(?:"([^"]+)"|''([^'']+)''|([^\s;&|)]+))|\bchdir\(\s*r?(?:"([^"]+)"|''([^'']+)'')')) { $x = Get-Full ($m.Groups[1].Value + $m.Groups[2].Value + $m.Groups[3].Value + $m.Groups[4].Value + $m.Groups[5].Value) $work; if ($x -and -not $places.Contains($x)) { $places.Add($x); if (-not $places.Contains($work)) { $places.Add($work) } } }
    # Every file or folder a name can mean there (North\list.csv and South\list.csv, when it goes to both).
    function Find-All([string]$tk) {
      $tk = $tk -replace '^(\$\{?PWD\}?(\.Path)?|\$\((pwd|Get-Location)\))[\\/]+', ''   # where it is now, said another way
      $got = New-Object System.Collections.Generic.List[string]; $f = Find-Named $tk; if ($f) { $got.Add($f) }
      if ($places.Count -gt 1 -and $tk.Length -le 400 -and $tk -notmatch '[*?<>|"]' -and $tk -notmatch '^(\\\\|//)\w') { foreach ($b in $places) { $f = Get-Full $tk $b; if ($f -and -not $got.Contains($f) -and ([IO.File]::Exists($f) -or [IO.Directory]::Exists($f))) { $got.Add($f) } } }
      return ,$got
    }
    # The rule for doing it without a question (review 12-31): every step that deletes is a plain one, every word of it is understood, and what it
    # names is a file (a copy of it is kept first), a temporary file, or not there at all. Anything else asks.
    $moves = '(?i)(?<![\w-])(mv|move|mi|ren|rni|rename|robocopy|rsync|ln|mklink|unzip|tar|7z\w*|unrar|subst|git)(\.exe)?(?![\w-])|\b(Move|Rename)-Item\b|\bExpand-Archive\b|\bExtractTo|\b(SymbolicLink|Junction|HardLink)\b|::Move|\.MoveTo\(|\.rename(Sync)?\(|\bos\.(rename|replace|link|symlink)|\bshutil\.move'
    $safeDel = $false; $safeDelFiles = New-Object System.Collections.Generic.List[string]; $safeUndo = $false; $safeUndoFiles = New-Object System.Collections.Generic.List[string]
    # Text that is handed to something that runs it can't be read this way.
    $hidden = @($always) + @($subs) + @(if ($shellText -match $runs -or $null -eq $steps) { $carried })
    $noEsc = $tool -eq 'PowerShell' -or $cmd -notmatch '\\["'']'
    $setsEnv = $false
    foreach ($m in [regex]::Matches($cmd, '(?i)\$env:(\w+)\s*=(?!=)|(?<![\w$])(HOME|TEMP|TMP|TMPDIR)=')) { $k = $m.Groups[1].Value + $m.Groups[2].Value; if ([regex]::Matches($cmd, '(?i)\$\{?(env:)?' + $k + '\b').Count -gt [regex]::Matches($cmd, '(?i)\$env:' + $k + '\s*=(?!=)').Count) { $setsEnv = $true } }
    function Test-SafeDelete {
      if ($null -eq $steps -or -not $noEsc -or $setsEnv -or @($hidden | Where-Object { $_ -match $delShort -or $_ -match $delLong }).Count) { return $false }
      foreach ($m in [regex]::Matches($code, $delLong)) { if ($m.Value -notmatch '(?i)^\s*Remove-Item$') { return $false } }
      foreach ($m in [regex]::Matches($code, $delShort)) { if ($m.Groups[1].Value -match '(?i)^(rimraf|shred|trash)$') { return $false } }
      $n = 0; $mv = "$cmdX`n$scriptText" -match $moves
      foreach ($st in $steps) {
        $w = Get-Verb $st; if (-not $w.Count -or $w[0].V -notmatch '(?i)^(/(usr/)?bin/)?(rm|del|rmdir|rd|erase|ri|unlink|Remove-Item)(\.exe)?$') {
          if ($w.Count -and $w[0].V -notmatch '(?i)^(echo|printf|which|man|grep|rg|Get-Command|Get-Help|Write-(Host|Output))$' -and @($w | Where-Object { -not $_.Q -and $_.V -match '(?i)^(.*/)?(rm|rmdir|unlink|Remove-Item|ri|del|rd|erase)$' }).Count) { return $false }
          continue }
        $n++; if ($st.Pipe -or $st.Dyn) { return $false }
        $deep = $false; $names = New-Object System.Collections.Generic.List[object]; $ended = $false
        for ($i = 1; $i -lt $w.Count; $i++) {
          $x = $w[$i]
          if (-not $ended -and -not $x.Q -and $x.V.StartsWith('-')) {
            if ($tool -ne 'PowerShell') { if ($x.V -eq '--') { $ended = $true } elseif ($x.V -match '^-[a-zA-Z]*[rR]|^--rec') { $deep = $true } elseif ($x.V -notmatch '^(-[fvidI]+|--(force|verbose|dir|interactive\S*|preserve-root))$') { return $false }; continue }
            if ($x.V -match '(?i)^-r') { $deep = $true } elseif ($x.V -match '(?i)^-(ErrorAction|EA|WarningAction|WA)$') { $i++ } elseif ($x.V -notmatch '(?i)^-((Literal)?Path|Force|Fo|Verbose|WhatIf|(ErrorAction|EA|WarningAction|WA|Confirm|Force|Verbose):\S+)$') { return $false }
            continue
          }
          $names.Add($x)
        }
        if (-not $names.Count) { return $false }
        foreach ($x in $names) {
          $v = $x.V
          if ($tool -ne 'PowerShell' -and $x.Dyn -and -not $setsEnv) { $v1 = [regex]::Replace($v, '^\$(\{(TEMP|TMP|TMPDIR)\}|(TEMP|TMP|TMPDIR)(?!\w))(?=/)', { param($m) $env:TEMP }); if ($v1 -ne $v -and $v1 -notmatch '[$`]') { $v = $v1 } else { return $false } }
          elseif ($x.Dyn) { return $false }
          if ($tool -ne 'PowerShell') { $v = [regex]::Replace($v, '^/tmp(?=/)', { param($m) $env:TEMP }) }
          if (-not $v.Trim() -or $v -match '[<>|"\[\]{}]|^[\\/]{2}|^[a-zA-Z]:(?![\\/])|^::|^\w{2,}:' -or $v -match '^~[^\\/]') { return $false }
          $rooted = $v -match '^([a-zA-Z]:|~|/[a-zA-Z]/)' ; if (-not $rooted -and $v -match '^[\\/]') { return $false }
          if (-not $rooted -and $placeUnk) { return $false }
          $star = $x.Glob -and $v -match '[*?]'
          foreach ($b in $(if ($rooted) { @($work) } else { @($places) })) {
            $dir = $v; $leaf = ''; if ($star) { $k = $v.LastIndexOfAny([char[]]'\/'); $leaf = $v.Substring($k + 1); $dir = $(if ($k -ge 0) { $v.Substring(0, $k + 1) } else { '.' }); if ($dir -match '[*?]') { return $false } }
            elseif ($v -match '[*?]') { continue }   # in quotes: no file is called that
            $f = Get-Full $dir $b -Exact; if (-not $f) { return $false }
            if (-not (Test-Under $f $cwd)) {
              # Only its own temporary files, and not another project that happens to be there.
              $t1 = @($env:TEMP, $env:TMP, [IO.Path]::GetTempPath() | Where-Object { $_ -and (Test-Under $f $_) -and ($f.TrimEnd('\').Length -gt $_.TrimEnd('\').Length) }).Count
              if (-not $t1 -or ($setsEnv -and $x.Dyn) -or [IO.Directory]::Exists((Join-Path $f 'BotBoard'))) { return $false }
              if ($mv) { return $false }   # something of the owner's may have been put there just before
              continue
            }
            if ($star) {
              if ($deep -or $leaf -match '^[*.]+$') { return $false }
              if ([IO.Directory]::Exists($f)) { foreach ($h in [IO.Directory]::EnumerateFiles($f)) { if ([IO.Path]::GetFileName($h) -like $leaf -and -not $safeDelFiles.Contains($h)) { $safeDelFiles.Add($h); if ($safeDelFiles.Count -gt $keepMax) { return $false } } } }
              if ($mv) { return $false }
              continue
            }
            if ([IO.File]::Exists($f)) { if (-not $safeDelFiles.Contains($f)) { $safeDelFiles.Add($f) }; if ($mv -and $deep) { return $false }; continue }
            if ([IO.Directory]::Exists($f)) {
              if ($f.TrimEnd('\') -ieq $cwd.TrimEnd('\')) { return $false }
              if (@('node_modules', '__pycache__') -contains [IO.Path]::GetFileName($f.TrimEnd('\')) -and -not $mv) { continue }   # made by programs, and made again
              $any = $true; try { $any = @([IO.Directory]::EnumerateFileSystemEntries($f) | Select-Object -First 1).Count -gt 0 } catch {}
              if ($any -or $mv) { return $false }; continue   # an empty folder: nothing is lost
            }
            if ($mv) { return $false }   # not there now, but it may be by then
          }
        }
      }
      return ($n -gt 0 -and $n -ge [regex]::Matches($code, $delShort).Count + [regex]::Matches($code, $delLong).Count)
    }
    # The same for going back to an older version: only files it names one by one.
    function Test-SafeUndo {
      if ($null -eq $steps -or -not $noEsc -or @($hidden | Where-Object { $_ -match $undoRx -or $_ -match '(?i)\bgit\b[^;|&\n]*\bcheckout\b' }).Count) { return $false }
      $n = 0; $named = 0
      foreach ($st in $steps) {
        $w = Get-Verb $st; if (-not $w.Count -or $w[0].V -notmatch '(?i)^(.*[\\/])?git(\.exe)?$') { continue }
        $i = 1; while ($i -lt $w.Count -and $w[$i].V.StartsWith('-')) { if ($w[$i].V -cmatch '^-[Cc]$') { if ($w[$i].V -ceq '-C' -and ($i + 1 -ge $w.Count -or $w[$i + 1].Dyn)) { return $false }; $i++ } elseif ($w[$i].V -ne '--no-pager') { return $false }; $i++ }
        if ($i -ge $w.Count) { continue }
        $sub = $w[$i].V; $rest = @($w | Select-Object -Skip ($i + 1)); $text = 'git ' + (($w | Select-Object -Skip $i | ForEach-Object { $_.V }) -join ' ')
        $isU = $text -match $undoRx; if ($isU) { $n++ } elseif ($sub -ne 'checkout') { continue }
        if ($sub -notmatch '^(checkout|restore)$' -or $st.Dyn) { return $false }
        $dash = -1; for ($k = 0; $k -lt $rest.Count; $k++) { if ($rest[$k].V -eq '--') { $dash = $k; break } }
        $files = New-Object System.Collections.Generic.List[object]
        for ($k = 0; $k -lt $rest.Count; $k++) {
          $v = $rest[$k].V; if ($k -eq $dash) { continue }
          if ($k -lt $dash -or $dash -lt 0) {
            if ($v -match '^(-q|--quiet|--worktree|-W|--staged|-S|--source=\S+|--progress|--no-progress)$') { continue }
            if ($v -match '^(-s|--source)$') { $k++; continue }
            if ($v -match '^(-b|-B|--orphan|-t|--track)$' -and -not $isU) { $files.Clear(); break }
            if ($v.StartsWith('-')) { return $false }
            if ($k -lt $dash) { if ($sub -eq 'checkout') { continue } }   # the version it goes back to
          }
          $files.Add($rest[$k])
        }
        foreach ($x in $files) {
          if ($x.Dyn -or $x.Glob -or $x.V -match '[*?\[:]' -and $x.V -notmatch '^[a-zA-Z]:[\\/][^*?\[:]*$' -or $placeUnk) { return $false }
          foreach ($b in $places) {
            $f = Get-Full $x.V $b -Exact; if (-not $f -or [IO.Directory]::Exists($f)) { return $false }
            if ([IO.File]::Exists($f)) { $named++; if (-not $safeUndoFiles.Contains($f)) { $safeUndoFiles.Add($f) } }
          }
        }
        if ($isU -and -not $files.Count) { return $false }
      }
      return ($n -ge [regex]::Matches($code, $undoRx).Count -and ($n -or $named))
    }
    # Is a file only read here? Where its name stands decides; not certain = no.
    $lookVerb = '(?i)^(cat|type|head|tail|grep|egrep|rg|awk|wc|ls|dir|less|more|diff|cmp|stat|file|du|test|\[|\[\[|if|md5sum|sha\d*sum|strings|cut|tr|jq|echo|printf|cd|pushd|Get-\w+|gc|gci|gi|Select-String|sls|Test-Path|Import-Csv|Compare-Object|Resolve-Path|Split-Path|Set-Location|Push-Location|sl|pdfinfo|start|explorer|code|open)$'
    $fromVerb = '(?i)^(cp|copy|cpi|Copy-Item|mv|move|mi|Move-Item|pdftotext|pandoc|magick|convert|ffmpeg|qpdf)(\.exe)?$'   # reads what it names first, writes the last
    $readSeen = @{}
    function Test-OnlyRead([string]$full, [string]$said) { $k = "$full|$said"; if (-not $readSeen.ContainsKey($k)) { $readSeen[$k] = Get-OnlyRead $full $said }; return $readSeen[$k] }
    function Get-OnlyRead([string]$full, [string]$said) {
      if ($null -eq $steps) { return $false }
      $seenIt = $false
      foreach ($st in $steps) {
        $w = Get-Verb $st; $vb = $(if ($w.Count) { $w[0].V } else { '' })
        foreach ($x in $st.W) {
          $hit = $false; foreach ($b in $places) { if ((Get-Full $x.V $b -Exact) -ieq $full -or (Get-Full $x.V $b) -ieq $full) { $hit = $true } }
          # $p = "C:\..." only gives it a name; OpenRead("C:\...") only reads.
          if ($x.V -match '^\$?(\w+)=.' -and $vars.ContainsKey($Matches[1])) { if ($said -and $x.V.IndexOf($said, [StringComparison]::OrdinalIgnoreCase) -ge 0) { $seenIt = $true }; continue }
          if ($hit -and $vb -match '^\$(\w+)$' -and $st.W.Count -eq 3 -and $st.W[1].V -eq '=' -and $vars.ContainsKey($Matches[1])) { $seenIt = $true; continue }
          if ($hit -and $x.At -gt 0 -and $src1.Substring([Math]::Max(0, $x.At - 60), [Math]::Min(60, $x.At)) -match '(?i)(::(OpenRead|OpenText|ReadAll\w+|ReadLines|Exists|Get\w+)|\b(StreamReader|FileInfo))\(\s*$') { $seenIt = $true; continue }
          if (-not $hit) { if ($said -and $x.V.IndexOf($said, [StringComparison]::OrdinalIgnoreCase) -ge 0 -and $x.V -ne $said) {
              # Inside a piece of program text: open('x') and the like, without a writing mode.
              foreach ($m in [regex]::Matches($x.V, [regex]::Escape($said), 'IgnoreCase')) {
                if ($x.V.Substring(0, $m.Index) -notmatch '(?i)\b(open|read\w*|load\w*|imread|ReadAll\w+|Document|Presentation|getsize|exists|stat)\(\s*[rb]{0,2}["'']$' -or $x.V.Substring($m.Index + $m.Length) -match '^["'']\s*,\s*(mode\s*=\s*)?["''][^"'']*[wax+]') { return $false } }
              $seenIt = $true }
            continue }
          $seenIt = $true
          if ($x.Out -eq '>') { return $false }; if ($x.Out -eq '<') { continue }
          if ($vb -match $lookVerb -or ($vb -match '(?i)^sed$' -and -not @($w | Where-Object { $_.V -match '^(-[a-zA-Z]*i|--in-place)' }).Count)) { continue }
          if ($vb -notmatch $fromVerb) { return $false }
          # The last one it names is where it goes; what follows it can only be switches (-Recurse -Force -ErrorAction Stop).
          $last = -1; for ($j = 1; $j -lt $w.Count; $j++) { if ($w[$j].V.StartsWith('-')) { if ($w[$j].V -match '(?i)^-(ErrorAction|EA|WarningAction|WA|Filter|Include|Exclude)$') { $j++ }; continue }; $last = $j }
          $k = $w.IndexOf($x); if ($k -eq $last -or ($k -gt 0 -and $w[$k - 1].V -match '(?i)^(-Dest\w*|-t|-o|--output)$')) { return $false }
        }
      }
      return $seenIt
    }
    $deepRx = '(?i)-Recurse\b|\bfind\b|\brglob\b|\bwalk\b|\*\*|AllDirectories|\brecursive\b'
    # "git checkout notes.md" throws changes away too; "git checkout draft-two" (a branch) doesn't.
    if (-not $isUndo -and $code -match ('(?i)' + $git + 'checkout\s')) {
      foreach ($m in [regex]::Matches($cmdX, '(?i)' + $git + 'checkout\s+([^;|&\n]+)')) {
        if ($m.Groups[1].Value -match '(^|\s)(-b|-B|--orphan|-t|--track)(\s|$)') { continue }
        foreach ($x in [regex]::Matches($m.Groups[1].Value, '"([^"]*)"|''([^'']*)''|(\S+)')) { $x1 = $x.Groups[1].Value + $x.Groups[2].Value + $x.Groups[3].Value; if ($x1 -notmatch '^-' -and ($x1 -match '[*?]' -or (Find-Named $x1))) { $isUndo = $true } }
      }
    }
    if ($isDelete) {
      $delTemp = $false; $delUnk2 = $false; $temps = @($env:TEMP, $env:TMP, [IO.Path]::GetTempPath()) | Where-Object { $_ }
      # What it deletes: the words in the parts of the command that do the deleting.
      foreach ($seg in ($cmdX -split '[;\r\n]|&&|\|\|')) {
        if (-not ($seg -match $delShort -or $seg -match $delLong)) { continue }
        if ($seg -match '(?i)\|\s*(%|foreach|ri\b|rm\b|del\b|Remove-Item)|\bxargs\b|\bfind\b|\bgit\b|::Delete|rmtree|\bos\.|\.unlink') { $delUnknown = $true; $delUnk2 = $true }
        # A search or a list handed to the deleting word: the files its wildcards reach.
        if ($delUnknown -and $seg -match '[*?]') {
          foreach ($f in (Expand-Words @([regex]::Matches($seg, '"([^"]*)"|''([^'']*)''|([^\s,(){}&|]+)') | ForEach-Object { $_.Groups[1].Value + $_.Groups[2].Value + $_.Groups[3].Value }) ($seg -match $deepRx) $false)) { if (-not $delFiles.Contains($f)) { $delFiles.Add($f) } }
        }
        $isFind = $seg -match '(?i)\bfind\b'
        # Only what follows the deleting word, up to the end of its { } block.
        $at = @([regex]::Match($seg, $delShort), [regex]::Match($seg, $delLong) | Where-Object { $_.Success } | ForEach-Object { $_.Index } | Sort-Object)[0]
        $seg = $seg.Substring($at); $cb = $seg.IndexOf('}'); if ($cb -gt 0) { $seg = $seg.Substring(0, $cb) }
        $w = @([regex]::Matches($seg, '"([^"]*)"|''([^'']*)''|([^\s,(){}&|]+)') | ForEach-Object { $_.Groups[1].Value + $_.Groups[2].Value + $_.Groups[3].Value } | Where-Object { $_ })
        foreach ($x in $w) {
          if ($x -match '^(-|//?[a-zA-Z]$|\d?>|\d+$)' -or $x -match '^(?i)(rm|del|rmdir|rd|erase|ri|Remove-Item|Clear-Content|shred|truncate|rimraf|trash|npx|bunx|cmd|cmd\.exe|sudo|if|else|try|catch|then|do|done|fi|SilentlyContinue|Stop|Ignore|Continue|Out-Null|/dev/null|NUL|true|false|\$null|\$true|\$false)$') { continue }
          if ($isFind) { continue }   # its folder is where it looks, not what it deletes
          # Its own temporary file, by a path or by the usual name for that folder: nothing of the owner's.
          $xt = [regex]::Replace($x, '^\$\{?(TEMP|TMP|TMPDIR)\}?(?=[\\/])|^/tmp(?=/)', { param($m) $env:TEMP }); $xf = $(if ($xt -match '[$`]') { $null } else { Get-Full ($xt -replace '[*?].*$', '') $work })
          if ($xf -and @($temps | Where-Object { (Test-Under $xf $_) -and $xf.TrimEnd('\').Length -gt $_.TrimEnd('\').Length }).Count) { $delTemp = $true; if (-not $careful) { continue } }
          $f = Find-Named $x
          if (-not $f) {
            $delUnk2 = $true; $hit = @(); if ($x -match '[*?]') { $hit = Expand-Words @($x) ($seg -match $deepRx) $false }
            foreach ($h in $hit) { if ($h -and -not $delFiles.Contains($h)) { $delFiles.Add($h) } }
            if (-not $hit.Count -or $x -match '[*?]$') { $delUnknown = $true }   # "Drafts\*" may take folders too
            continue
          }
          if (Test-Path -LiteralPath $f -PathType Container) { if (-not $delDirs.Contains($f)) { $delDirs.Add($f) } }
          elseif (-not $delFiles.Contains($f)) { $delFiles.Add($f) }
        }
      }
      $what = if ($delDirs -contains $cwd) { 'this whole project folder and everything in it' } elseif ($delDirs.Count) { "the folder $(Join-Names $delDirs) and everything in it" + $(if ($delFiles.Count) { ", and $(Join-Names $delFiles)" }) } elseif ($delFiles.Count) { Join-Names $delFiles } else { '' }
      if (-not $what) { $delUnknown = $true }
      $delWhy = $(if (-not $what) { "This deletes something, and I can't tell exactly what." } elseif ($delUnknown) { "This deletes $what, and maybe more." } else { "This deletes $what." })
      if ($careful) { $reasons.Add($delWhy) }
    }
    if ($isUndo) {
      $undoFiles = New-Object System.Collections.Generic.List[string]
      foreach ($seg in ($cmdX -split '[;\r\n]|&&|\|\|')) {
        if ($seg -notmatch $undoRx -and $seg -notmatch ('(?i)' + $git + 'checkout\s')) { continue }
        foreach ($m in [regex]::Matches($seg, '"([^"]*)"|''([^'']*)''|([^\s,(){}&|]+)')) {
          $x = $m.Groups[1].Value + $m.Groups[2].Value + $m.Groups[3].Value
          if ($x -and $x -notmatch '^-' -and $x -ne '.') { $f = Find-Named $x; if ($f -and (Test-Path -LiteralPath $f -PathType Leaf) -and -not $undoFiles.Contains($f)) { $undoFiles.Add($f) } }
        }
      }
      $undoWhy = $(if ($undoFiles.Count) { "This throws away the latest changes to $(Join-Names $undoFiles)." } else { "This throws away recent changes, and I can't tell exactly which." }); if ($careful) { $reasons.Add($undoWhy) }
    }
    # 2 Send. The common ways; a script file or a program can still send without showing it here.
    $arg = '(?:@\{[^}]*\}|(?!&&)[^;|\n])*?'   # the rest of one command, also past a @{ a = 1; b = 2 }
    $http = '["'']?(POST|PUT|PATCH|DELETE|MERGE)\b'
    $sends = @(
      ('(?i)' + $git + '((?<!\bstash\s+)push|send-email)(?=\s|$)'),
      '(?i)\bSend-MailMessage\b|\.Send(Mail|Async|MailAsync)?\(|\bsendmail\(|\bsend_message\(',
      ($at0 + '(scp|sftp|ftp|rsync|pscp|psftp|ssh|plink|ncat|telnet)(\.exe)?(?=\s)'),
      ('(?i)\b(Invoke-WebRequest|Invoke-RestMethod|iwr|irm|curl|wget)\b' + $arg + '\s-(Method[:\s]+' + $http + '|Body\b|InFile\b|Form\b)'),
      ('(?i)\bcurl(\.exe)?\b' + $arg + '\s(-X\s*' + $http + '|--request[=\s]+' + $http + '|--data|--json|--form|--upload-file|(?-i:-[sSfLkvigNOJ#]*[dFT]))'),
      ('(?i)\bwget(\.exe)?\b' + $arg + '\s--(post-(data|file)|body-(data|file)|method[=\s]+' + $http + ')'),
      '(?i)\bgh(\.exe)?\s+(gist|pr|issue|release|repo|label|project|secret|variable|workflow|run|ssh-key|gpg-key|cache|codespace)\s+(create|new|edit|delete|comment|close|reopen|merge|review|ready|upload|fork|rename|archive|sync|transfer|set|run|rerun|cancel|enable|disable|lock|pin|add|remove)\b',
      ('(?i)\bgh(\.exe)?\s+api\b' + $arg + '\s(-X\s*' + $http + '|--method[=\s]+' + $http + '|-f\s|--field|--raw-field|--input)'),
      '(?i)\baws(\.exe)?\s+\S+\s+(cp|mv|sync|rm|publish|(put|send|create|delete)-\S+)|\bgsutil\b[^;|\n]*\s(cp|mv|rsync|rm)\s|\bgcloud\s+storage\s+(cp|mv|rsync|rm)\b|\bazcopy(\.exe)?\s+(copy|cp|sync|rm|remove)\b|\brclone(\.exe)?\s+(copy|copyto|move|moveto|sync|bisync|delete|purge)\b',
      '(?i)\b(npm|pnpm|yarn|bun|cargo)\s+publish\b|\btwine\s+upload\b|\bdocker\s+push\b|\b(vercel|netlify|firebase|wrangler|surge)\s+(deploy|publish)\b',
      # Putting a site or an app online (review 12-24). "vercel" and "surge" on their own already publish.
      ($at0 + '(vercel(?!\s+(dev|login|logout|whoami|list|ls|logs?|inspect|pull|build|link|init|help|-v|--version|--help)\b)|surge(?!\s+(list|login|logout|whoami|--help|--version)\b)|gh-pages)(?=[\s;|&)]|$)'),
      '(?i)\b(wrangler|netlify|firebase|flyctl|fly|railway|serverless|sls|sst|amplify|supabase|convex|gcloud|az|eb|cdk)\b[^;|&\n]*\s(deploy|publish|up)(?=[\s;|&)]|$)|\b(npm|pnpm|yarn|bun)\s+(run\s+|run-script\s+)?(deploy|publish|release|ship)(:[\w:-]+)?(?=[\s;|&)]|$)|\b(terraform|kubectl|pulumi)\s+(apply|up|destroy|delete)\b',
      '(?i)\.Upload(File|String|Data|Values)\w*\(|\.(Post|Put|Patch|Delete|Send)Async\(|\bStart-BitsTransfer\b[^;\n]*Upload',
      '(?i)\b(requests|httpx|session|client|axios)\.(post|put|patch|delete)\(|\burlopen\([^)\n]*\bdata\s*=|\bsmtplib\b'
    )
    $isSend = $false
    foreach ($rx in $sends) { if ($code -match $rx) { $isSend = $true; break } }
    # The method given on the side: @{ Method = 'Post' } with a web command, or method: 'POST' in a script.
    if (-not $isSend -and $code -match '(?i)\b(Invoke-WebRequest|Invoke-RestMethod|iwr|irm|fetch|urlopen|Request)\b' -and $cmdX -match ('(?i)\bmethod["'']?\s*[:=]\s*' + $http)) { $isSend = $true }
    if ($isSend) { $reasons.Add('This sends something out of this computer.') }
    if ($code -match '(?i)\b(powershell|pwsh)(\.exe)?\b[^\n;|]*\s-e(c|nc\w*)?\s') { $reasons.Add('This runs a scrambled command that I can''t read.') }
    # Editors that change files where they are, and unpacking (review 12-24).
    $inPlace = '\bsed\b[^|;\n]*?\s(-[a-zA-Z]*i|--in-place)|\b(perl|ruby)\b[^|;\n]*?\s-\w*i|\binplace\b|\btruncate\b[^|;\n]*\s(-s|--size)|\btee\b|\bTee-Object\b|\bExpand-Archive\b|\bunzip\b|\bExtractTo(Directory|File)\b|\btar\b[^|;\n]*\s-?\w*x|\b7z\w*(\.exe)?\s+[xe]\b|\bunrar\b|\bshutil\.(copy|move)|\bos\.(rename|replace)\(|\bwriteFile(Sync)?\(|\b(rename|copyFile)(Sync)?\(|\bmogrify\b(?![^|;\n]*\s-path\s)|\bexiftool\b(?![^|;\n]*\s-o\s)[^|;\n]*\s-[\w:]+=|\bexiftool\b[^|;\n]*overwrite_original'
    $makesRx = '\.save(fig|_?as)?\(|\.to_(csv|excel|json|parquet)\(|\b(ExcelWriter|imwrite)\(|\b(mogrify|exiftool)\s|\b(pandoc|magick|convert|ffmpeg|qpdf|pdftk|gswin\w*|soffice)(\.exe)?\s'   # these make a file, mostly a new one
    # Judged by what the command does, not by words it only searches for (12-29: a grep for "Remove-Item" counted as writing).
    $script:shellWrites = $code -match '(?i)(\bSet-Content\b|\bAdd-Content\b|\bOut-File\b|\bMove-Item\b|\bRename-Item\b|\bCopy-Item\b|\bNew-Item\b|\bmv\b|\bcp\b|\bsed\s+-i|(?<![\d-])>(?!&)|::(Write|Append|Copy|Move|Delete|Replace)|\bRemove-Item\b|\bClear-Content\b)' -or $shellText -match $copyRx -or $code -match ('(?i)' + $inPlace + '|' + $makesRx)
    # BotBoard installing or updating itself: one question, whatever else the command names (12-29).
    if ($code + $cmdX -match '(?i)install_v1\.ps1\b[^\n;|]*\s-(Zip|Update)\b' -and ($careful -or -not (Test-AskedUpdate))) { $reasons.Add('This updates BotBoard itself: its own program folder and its entry in Claude, not your project.') }
    # 5 Outside the folder: quoted paths first (they may hold spaces), then unquoted ones.
    $cands = New-Object System.Collections.Generic.List[string]
    foreach ($q in $quoted) { if ($q -match '^\s*([a-zA-Z]:[\\/]|\\\\[\w.$-]{2,}\\[\w$]|//[\w.$-]{2,}/[\w$]|/[a-zA-Z]/|~[\\/]|\.\.([\\/]|$))') { $cands.Add($q) } }
    foreach ($m in [regex]::Matches($bare, '(?i)(?<![\w.])([a-z]:[\\/][^\s|;,)"]*|(?<!\\)\\\\[\w.$-]{2,}\\[\w$][^\s|;,)"]*|(?<![:/])//[\w.$-]{2,}/[\w$][^\s|;,)"]*|/[a-z]/[^\s|;,)"]*|~[\\/][^\s|;,)"]*|\.\.(?=[\\/\s;|)]|$)[^\s|;,)"]*)')) { $cands.Add($m.Value) }
    # And inside "$( )": OUT="$(mv notes.txt /c/Users/Public/)" goes there just the same.
    foreach ($a in $subs) { foreach ($m in [regex]::Matches($a, '(?i)(?<![\w.])([a-z]:[\\/][^\s|;,)"'']*|(?<![\\\w:/])(?:\\\\|//)[\w.$-]{2,}[\\/][\w$][^\s|;,)"'']*|/[a-z]/[^\s|;,)"'']*|~[\\/][^\s|;,)"'']*)')) { $cands.Add($m.Value) } }
    # Outside the project without a question: only when it's certain that nothing that is there changes (second review, 12-31). Else it asks, as 0.2.1 did.
    $lookMore = '(?i)^(Where-Object|where|\?|ForEach-Object|foreach|%|Sort-Object|Select-Object|select|Measure-Object|measure|Format-\w+|ft|fl|Out-(String|Null|Host)|Write-(Host|Output)|ConvertTo-(Json|Csv)|ConvertFrom-(Json|Csv)|sort|uniq|nl|tac|basename|dirname|realpath|true|false|for|in|done|fi|while|find|sed|column|exit|sleep|Start-Sleep|date|Get-Date)$'
    function Test-LookStep($st) {
      foreach ($x in $st.W) { if ($x.Out -eq '>' -and $x.V -notmatch '(?i)^(/dev/null|\$null|NUL|&\d)$') { return $false } }
      $w = Get-Verb $st; if (-not $w.Count) { return $true }
      $v = $w[0].V
      if ($v -match '^[$"\d(-]' -or $w[0].Q) { return ($w.Count -lt 2 -or $w[1].V -notmatch '^[-+]?=$' -or $w.Count -lt 3 -or $w[2].Q -or $w[2].V -match $lookVerb -or $w[2].V -match '^[$\d"@[]') }
      if ($v -match '^\w+=') { return $true }
      if ($v -notmatch $lookVerb -and $v -notmatch $lookMore) { return $false }
      if ($v -match '(?i)^(sed|find|awk|sort)$' -and @($w | Where-Object { $_.V -match '^(-[a-zA-Z]*i[a-zA-Z.]*|--in-place.*|-exec(dir)?|-ok(dir)?|-delete|-fprint\S*|-fls|-o|--output\S*|inplace)$' -and -not ($v -eq 'find' -and $_.V -match '^-(iname|ipath|iregex|inum|o)$') -or ($v -match '^(awk|sed)$' -and $_.V -match '>|\|\s*"|(^|[;/\d\s])w\s|system\(') }).Count) { return $false }
      return $true
    }
    $allLook = $false
    if ($null -ne $steps -and -not $isShellTool -and -not $isDelete -and -not $isUndo -and -not $always.Count -and $shellText -notmatch $runs -and $code -notmatch '(?i)::(Write|Append|Copy|Move|Delete|Replace|Create|Set)|\.(Delete|MoveTo|CopyTo|Save\w*|Set\w+|Write\w*|Create\w*|Extract\w*)\(') {
      $allLook = $true; foreach ($st in $steps) { if (-not (Test-LookStep $st)) { $allLook = $false; break } } }
    function Test-OutFine([string]$full, [string]$c) {
      if ($allLook -or (Test-OnlyLooks $cmdX)) { return $true }
      # A plain copy to a name that isn't taken there.
      if (Test-OnlyLooks $cmdX -Make) {
        foreach ($m1 in $script:made) { foreach ($t in $m1.To) {
          if (Test-Under $t $cwd) { continue }
          if ([IO.File]::Exists($t)) { return $false }
          if ([IO.Directory]::Exists($t)) { foreach ($x in $m1.From) { $l1 = ($x.TrimEnd('/', '\') -split '[\\/]')[-1]; if ($l1 -match '[*?]|^\.*$' -or (Test-Path -LiteralPath (Join-Path $t $l1))) { return $false } } }
        } }
        return $true
      }
      $wr1 = $script:shellWrites -or $cmdX -match '(?i)\bExport-(Csv|Clixml|Excel)\b|\.write_(text|bytes)\(|\bopen\([^)]*,\s*(mode\s*=\s*)?[''"][wax]|\.save\w*\(|\.to_(csv|excel|json|parquet)\('
      if (-not $wr1 -and -not $isDelete -and -not $isUndo) { return $true }
      if ($null -eq $steps -or $isDelete -or $isUndo -or @($places | Where-Object { Test-Outside $_ }).Count) { return $false }
      if ([IO.File]::Exists($full)) { return ((Test-OnlyRead $full $c) -and $code -notmatch '(?i)(?<![\w-])(mv|move|mi|Move-Item|xargs)(?![\w-])') }
      # A folder: not when it goes through the files there and writes, or works out a name in it.
      if ([IO.Directory]::Exists($full)) { return ($cmdX -notmatch '(?i)\bForEach(-Object)?\b|\|\s*%|\bfor\s+\w+\s+in\b|\s-exec(dir)?\s|\bxargs\b|\bJoin-Path\b|\bpath\.join\b|\bglob\b|\bPath\(|[*]') }
      return $true
    }
    # It goes through files one by one and writes back into each ("for f in ...; do sed -i ... $f").
    $loopOut = $cmdX -match '(?im)\bForEach(-Object)?\b|\|\s*%|\bfor\s+\w+\s+in\b|\s-exec(dir)?\s|\bxargs\b' -and @($steps | Where-Object { $_ } | Where-Object { $w = Get-Verb $_; @($_.W | Where-Object { $_.Out -eq '>' -and $_.V.StartsWith('$') }).Count -or ($w.Count -and $w[0].V -match '(?i)^(Set-Content|Clear-Content|Add-Content|Out-File|sc|ac|truncate|mogrify)$' -and @($w | Where-Object { $_.Dyn }).Count) -or ($w.Count -and $w[0].V -match '(?i)^(sed|perl)$' -and @($w | Where-Object { $_.V -match '^(-\w*i|--in-place)' }).Count -and @($w | Where-Object { $_.Dyn }).Count) }).Count
    $ownIn = $false
    $progDirs = @($env:ProgramFiles, ${env:ProgramFiles(x86)}, $env:windir, $(if ($env:LOCALAPPDATA) { Join-Path $env:LOCALAPPDATA 'Programs' })) | Where-Object { $_ }
    foreach ($c in $cands) {
      if ($c -match '^/[a-zA-Z]/[a-zA-Z]{0,3}$' -and $code -match '(?i)\b(sed|awk|grep|perl)\b') { continue }   # sed's /a/p is a pattern, not drive A
      # cd North; cd ../South: where that leads is worked out already ($places), and it stays in the project.
      if (-not $careful -and $c.StartsWith('..') -and -not $placeUnk -and -not @($places | Where-Object { Test-Outside $_ }).Count -and [regex]::Matches($cmdX, '(?im)(?:^|[;&|(\n{])\s*(?:cd|chdir|pushd|sl|Set-Location|Push-Location)\s+["'']?' + [regex]::Escape($c)).Count -eq [regex]::Matches($cmdX, '(?<![\w.])' + [regex]::Escape($c)).Count) { continue }
      $full = Get-Full $c $work
      if ($full -match '^[a-zA-Z]:\\' -and -not [IO.Directory]::Exists($full.Substring(0, 3))) { continue }   # no such drive
      # Running an installed program is not working outside the project; what it is given still counts.
      if (@($progDirs | Where-Object { Test-Under $full $_ }).Count -and $cmdX -match ('(?im)(?:^|[;&|({=])\s*(?:[&.]\s*)?["'']?' + [regex]::Escape($c))) { continue }
      # Reading a file the owner named, or copying it in: no box. Moving, deleting, writing to it or taking it anywhere else still asks.
      if ((Test-Outside $full -Shell) -and (Test-NamedByOwner $full) -and (Test-OnlyLooks $cmdX)) { continue }
      # BotBoard's own steps, run from where the add-on is, and its own download.
      if (((Test-Under $full (Join-Path $aboutDir 'addon\botboard\scripts')) -or (Test-Under $full (Join-Path $script:plugRoot 'scripts'))) -and (Test-OnlyRun $c)) { continue }
      if (Test-OwnZip $full) { <#unpacked to look at it in a named temporary folder: fine; to a place it doesn't say, or into the add-on: asks#> if ($cmdX -match '(?i)\b(Expand-Archive|unzip|ExtractTo(Directory|File)|tar|7z\w*)\b[^\n;|]*(\$[\w({]|[\s\\/"'']addon\b)') { $ownIn = $true }; continue }
      if (-not $full -and -not $careful -and $script:shellWrites -and $c -match '[*?]' -and (Test-Outside (Get-Full ($c -replace '[^\\/]*[*?].*$', '') $work) -Shell)) {
        # Changing whatever a star matches out there: no copies, so it asks. Only reading or copying them in doesn't.
        $ed = @($steps | Where-Object { $_ } | ForEach-Object { $w = Get-Verb $_; if ($w.Count -and @($_.W | Where-Object { $_.V -eq $c }).Count) { $w[0].V } } | Where-Object { $_ -match '(?i)^(sed|perl|ruby|truncate|Set-Content|Clear-Content|Add-Content|sc|ac|mogrify|exiftool|tee)$' })
        if ($null -eq $steps -or $ed.Count -or $loopOut) { $reasons.Add("This may change files outside your project folder: $c."); break }
      }
      if (-not $full) { continue }   # a star in it: no single file or folder (review 12-29: this stopped the whole check)
      if ($full.TrimEnd('\') -ieq (Join-Path $HOME 'Downloads') -and $cmdX -notmatch $putRx -and $cmdX -match '(?i)-Filter\s+["'']?\*?BotBoard' -and $cmdX -notmatch '(?i)-Filter\s+(?>["'']?)(?!\*?BotBoard)') { continue }   # only looking for its own zip there
      if ($script:shellWrites -and @($homes | Where-Object { Test-Under $full (Join-Path $_ 'addon') }).Count) { if ($careful -or -not (Test-AskedUpdate)) { $reasons.Add("This may change BotBoard itself, as an update does ($full)."); break } else { continue } }
      if (Test-Outside $full -Shell) {
        $why1 = "This $(if ($script:shellWrites) { 'may change' } else { 'uses' }) something outside your project folder: $full."
        if ($careful -or $full -match $hideRx) { $reasons.Add($why1); if ($full -match $hideRx) { $hideHit.Add($why1) }; break }
        # Something else under the name of BotBoard's own download: an update would unpack it.
        if ($full -match $ownZip -and ($code -match $putRx -or $code -match '(?i)\b(Invoke-WebRequest|Invoke-RestMethod|iwr|irm|curl|wget|Start-BitsTransfer|DownloadFile\w*)\b') -and -not (Test-OnlyRead $full $c)) { $reasons.Add("This puts something in the place of BotBoard's own download ($full)."); break }
        if ($script:shellWrites -and ($full.StartsWith('\\') -or ($loopOut -and [IO.Directory]::Exists($full))) -and -not (Test-OnlyRun $c)) { $reasons.Add($why1); break }   # another computer, or every file in a folder out there
        if ($careful -or (Test-OutFine $full $c)) { Add-Soft $why1 } else { $reasons.Add($why1); break }
      }
    }
    if ($ownIn -and -not ($reasons -like '*BotBoard itself*') -and ($careful -or -not (Test-AskedUpdate))) { $reasons.Add('This may change BotBoard itself, as an update does.') }
    # The chat itself moved out of the project: plain file names now mean files out there.
    if (Test-Outside $work) { $why1 = "This works outside your project folder, in $work."; if (-not $careful -and -not $allLook) { $reasons.Add($why1) } elseif ($script:shellWrites) { Add-Soft $why1 } }
    # 6, 7 and the copy: files the command names, when it writes, moves or deletes.
    $modeW = ',\s*(mode\s*=\s*)?[''"][wax]b?t?\+?[''"]\s*[,)]|\bopen\(\s*[''"][wax]b?t?\+?[''"]\s*[,)]'   # open(..., 'w')
    $hardRx = '(?i)(\bSet-Content\b|\bAdd-Content\b|\bOut-File\b|\bMove-Item\b|\bRename-Item\b|\bCopy-Item\b|\bNew-Item\b|\bmv\b|\bcp\b|\bsed\s+-i|::(Write|Append|Copy|Move|Delete|Replace)|\.write_(text|bytes)\(|\bRemove-Item\b|\bClear-Content\b|' + $modeW + '|' + $inPlace + ')'
    $writeRx = $hardRx.TrimEnd(')') + '|(?<![\d-])>|\bopen\([^)]*[''"][wa]|' + $makesRx + ')'
    # A script of the project that the command runs: read it too, only to know which files need a copy first.
    $scriptText = ''; $shellScript = ''; $scriptDirs = New-Object System.Collections.Generic.List[string]
    if ($code -match '(?i)\b(python[\d.]*|py|node|bash|sh|powershell|pwsh|perl|ruby|deno|bun|cmd)(\.exe)?\b|(?m)(?:^|[;&|])\s*(?:[&.]\s*)?\.?[\\/]') {
      foreach ($m in [regex]::Matches($cmdX, '(?i)"([^"]+\.(?:py|ps1|sh|js|mjs|cjs|rb|pl|bat|cmd))"|''([^'']+\.(?:py|ps1|sh|js|mjs|cjs|rb|pl|bat|cmd))''|([^\s;|&()"'']+\.(?:py|ps1|sh|js|mjs|cjs|rb|pl|bat|cmd))(?=[\s;|&)]|$)')) {
        $f = Find-Named ($m.Groups[1].Value + $m.Groups[2].Value + $m.Groups[3].Value)
        if ($f -and ((Test-Under $f $cwd) -or @($env:TEMP, $env:TMP | Where-Object { $_ -and (Test-Under $f $_) }).Count) -and -not (Test-Under $f (Join-Path $base 'tools')) -and [IO.File]::Exists($f) -and (Get-Item -LiteralPath $f).Length -lt 300KB) { $st1 = [IO.File]::ReadAllText($f); $scriptText += "`n" + $st1; if ($f -match '(?i)\.(ps1|sh|bat|cmd)$') { $shellScript += "`n" + $st1 }; $scriptDirs.Add((Split-Path $f)) }
      }
    }
    # A script that this same command writes and then runs: its text is in the command.
    if ($carried.Count) { foreach ($m in [regex]::Matches($cmdX, '(?i)(?:>|\b(?:Set-Content|Out-File|tee|WriteAllText)\b)[^\n;|]*?([\w.-]+\.(?:py|ps1|sh|js|mjs|cjs|rb|pl|bat|cmd))(?![\w.])')) { if ([regex]::Matches($cmdX, '(?i)(?<![\w.-])' + [regex]::Escape($m.Groups[1].Value) + '(?![\w.])').Count -gt 1) { $scriptText += "`n" + ($carried -join "`n"); break } } }
    if ($scriptText) {
      if (-not $isSend -and $scriptText -match '(?i)\bsmtplib\b|\bSend-MailMessage\b|\bSmtpClient\b|(?m)^\s*(import|from)\s+[^\n#]*\b(sendgrid|mailgun|mailchimp\w*|nodemailer)\b|\brequire\(\s*[''"][^''"]*(sendgrid|mailgun|mailchimp|nodemailer)|\bapi\.(sendgrid|mailgun|mailchimp)\.') { $reasons.Add('This runs a script in your project that can send email.') }
      if (-not $isDelete -and $scriptText -match '(?im)\brmtree\(|\bRemove-Item\b[^\n;|]*\s-Rec\w*\b|(?:^|[;&|({])\s*(?:sudo\s+)?rm\s+-\w*r|(?:^|[;&|(@])\s*(?:rd|rmdir)\s+/s|\bfs(\.promises)?\.(rm|rmSync|rmdir|rmdirSync)\(|\[(System\.)?IO\.Directory\]::Delete') { $reasons.Add('This runs a script in your project that can delete whole folders.') }
    }
    if (-not $careful) {
      if ($isDelete) { $safeDel = -not $isShellTool -and (Test-SafeDelete); foreach ($f in $safeDelFiles) { if (-not $delFiles.Contains($f)) { $delFiles.Add($f) } } }
      if ($isUndo) { $safeUndo = -not $isShellTool -and (Test-SafeUndo); foreach ($f in $safeUndoFiles) { if (-not $undoFiles.Contains($f)) { $undoFiles.Add($f) } } }
      # A script that deletes files one by one: fine when the last backup holds them, or copies can be kept of what is newer.
      if (-not $isDelete -and $scriptText -match '(?i)\bos\.(remove|unlink)\(|\.unlink\(|\bRemove-Item\b|(?m)^\s*rm\s|\bfs(\.promises)?\.unlink(Sync)?\(|\[(System\.)?IO\.File\]::Delete' -and -not ($reasons -like '*delete whole folders*')) { $unpackWhy = 'This runs a script in your project that can delete files.' }
    }
    # What a plain command copies or converts, and where to (nothing else in it changes a file).
    $onlyLook = (Test-OnlyLooks $cmdX) -and $cmdX -notmatch $putRx   # before the next line: both fill the same list
    $plain = Test-OnlyLooks $cmdX -Make; $made = $script:made
    # Programs that make a file from another one (a resized photo, a table saved as something else): the file it reads is left as it is, unless
    # the result goes back into it. $onlyMakes = nothing else in the command writes; $madeFiles = where the results go, as far as it says so.
    $mix = "$cmdX`n$scriptText"; $madeFiles = New-Object System.Collections.Generic.List[string]
    $noNull = [regex]::Replace("$shellText`n$shellScript", '(\d|&|\*)?>\s*(&\d|/dev/null|\$null)', ' ')
    $onlyMakes = $mix -match ('(?i)' + $makesRx) -and $mix -notmatch $hardRx -and $shellText -notmatch $copyRx -and $noNull -notmatch '(?<![\d-])>' -and -not $isDelete -and -not $isUndo
    if ($onlyMakes) {
      # Where each .save(...) goes: a name that's written there, or one set before. The same words where a file is opened: back into that file.
      $tight = [regex]::Replace([regex]::Replace($mix, '[ \t]+', ''), '\bstr\(([\w.\[\]]+)\)', '$1')
      foreach ($m in [regex]::Matches($tight, '(?i)(?:\.(?:save(?:fig|_?as)?|to_(?:csv|excel|json|parquet))|\b(?:ExcelWriter|imwrite))\(((?:[^(),\n]|\((?:[^()\n]|\([^()\n]*\))*\))+)')) {
        $x = $m.Groups[1].Value; $lit = [regex]::Match($x, '^[rfRF]?["'']([^"''{}]+)["'']$')
        $same = @($x); if ($x -match '^[A-Za-z_]\w*$') { foreach ($m2 in [regex]::Matches($tight, '(?m)(?:^|[;"''])([A-Za-z_]\w*)=([A-Za-z_]\w*)(?=[;"'']|\r?$)')) { if ($m2.Groups[1].Value -ceq $x) { $same += $m2.Groups[2].Value } elseif ($m2.Groups[2].Value -ceq $x) { $same += $m2.Groups[1].Value } } }
        foreach ($x2 in $same) { if ($tight.Substring(0, $m.Index) -match ('(?i)\b(?:open|load_workbook|load|Document|Presentation|read_\w+|ExcelFile|imread)\(' + [regex]::Escape($x2) + '[,)]')) { $onlyMakes = $false } }   # before it's saved: afterwards it's only a check
        if (-not $lit.Success -and $x -match '^[a-z_]\w*$') { $lit = [regex]::Match($mix, '(?im)(?:^|[;\n"''])\s*' + $x + '\s*=\s*[rf]?["'']([^"''{}]+)["'']') }
        if ($lit.Success) { $f = Find-Named ($lit.Groups[1].Value); if ($f) { $madeFiles.Add($f) } }
      }
      # magick "$f" -resize 50% "$f": back into the same file.
      if ($mix -match '(?im)\b(magick|convert|ffmpeg|qpdf|pandoc)(\.exe)?\b[^;\n]*?\s("?\$\{?[\w.]+\}?"?)\s(?:[^;\n]*\s)?\3\s*(?=[;\n&|}]|$)') { $onlyMakes = $false }
      $cp1 = Get-CmdParts $cmdX
      if ($null -eq $cp1) { $onlyMakes = $false }
      else {
        foreach ($ws in $cp1) {
          $w = @($ws); if ($w[0] -notmatch '(?i)^.(.*[\\/])?(magick|convert|ffmpeg|qpdf|pandoc|pdftk|gswin\w*|mogrify|exiftool)(\.exe)?$') { continue }
          $prog = $Matches[2].ToLowerInvariant(); $xs = @()
          # The place it names itself: -o x, --output=x, -path x.
          for ($i = 1; $i -lt $w.Count; $i++) { if ($w[$i] -match '(?i)^.(-o|--output|output|-path)$') { if ($i + 1 -lt $w.Count) { $xs += $w[$i + 1].Substring(1) } } elseif ($w[$i] -match '(?i)^.(--output=|-sOutputFile=)(.+)$') { $xs += $Matches[2] } }
          # Else the last word, for programs that work that way. Only showing something about a file makes nothing (third look, 12-29).
          if (-not $xs.Count -and $w.Count -gt 2 -and (($prog -match '^(magick|convert)$' -and $w[1] -notmatch '(?i)^.identify$') -or ($prog -eq 'qpdf' -and -not @($w | Where-Object { $_ -match '(?i)^.--(check|show-|is-|list-|requires-)' }).Count))) { $xs += $w[$w.Count - 1].Substring(1) }
          if ($prog -eq 'ffmpeg') { for ($i = 1; $i -lt $w.Count; $i++) { if ($w[$i] -match '^.[^-].*\.\w{2,5}$' -and $w[$i - 1] -ne 'b-i') { $xs += $w[$i].Substring(1) } } }   # several results at once
          foreach ($x in $xs) { $f = Find-Named ($x -replace '^\w{2,}:', ''); if ($f) { $madeFiles.Add($f) } }
        }
      }
    }
    function Test-MadeHere([string]$f) { foreach ($x in $madeFiles) { if ($f -ieq $x -or ([IO.Directory]::Exists($x) -and (Test-Under $f $x))) { return $true } }; return $false }
    # Was this page read before it's written, by the same command? Reading something else first is no excuse for writing over it (review 12-29).
    function Test-ReadsPage([string]$full) {
      $name = [IO.Path]::GetFileName($full); $leaf = [regex]::Escape($name); $st = @([regex]::Split([regex]::Replace($mix, '(`|\\)\r?\n', ' '), '[;\n]|&&|\|\|')); $lastW = -1
      # Does this text name the page: by its name, by a star that fits it, or by something filled from it ($p, f, a loop over it)?
      $known = New-Object System.Collections.Generic.HashSet[string]; $inBoardDir = @($bases | Where-Object { $_.TrimEnd('\') -ieq $base.TrimEnd('\') }).Count -gt 0
      $names = { param($t)
        if ($t -match "(?i)$leaf") { return $true }
        foreach ($m in [regex]::Matches($t, '[\w.\\/:$-]*[*?][\w.*?\\/-]*')) { $l = ($m.Value -split '[\\/]')[-1]; if ($l -and $name -like $l -and ($m.Value -match '(?i)BotBoard|\$' -or ($m.Value -notmatch '[\\/]' -and ($inBoardDir -or $t -match '(?i)BotBoard')))) { return $true } }
        foreach ($m in [regex]::Matches($t, '[A-Za-z_]\w*')) { if ($known.Contains($m.Value)) { return $true } }
        return $false }
      foreach ($k in 1..4) {
        $n0 = $known.Count
        foreach ($m in [regex]::Matches($mix, '(?im)\$?\b([a-z_]\w*)\s*=(?!=)\s*([^;\n]+)|\bwith\s+([^\n]+?)\s+as\s+([a-z_]\w*)|\b(?:for|foreach)\s*\(?\s*\$?([a-z_]\w*)(?:\s*,\s*[a-z_]\w*)*\s+in\s+([^\n{]+)')) {
          $id = $m.Groups[1].Value + $m.Groups[4].Value + $m.Groups[5].Value; if (-not $known.Contains($id) -and (& $names ($m.Groups[2].Value + $m.Groups[3].Value + $m.Groups[6].Value))) { [void]$known.Add($id) }
        }
        # What a function is given, when it's called with the page.
        foreach ($m in [regex]::Matches($mix, '(?im)\b(?:def|function)\s+([\w-]+)\s*\(([^)]*)\)')) { if ($mix -match ('(?i)(?<!def\s|function\s)\b' + [regex]::Escape($m.Groups[1].Value) + '\b[^;\n]*' + $leaf)) { foreach ($a in [regex]::Matches($m.Groups[2].Value, '(?:^|,)\s*(?:\[[^\]]*\])?\s*\$?([a-z_]\w*)', 'IgnoreCase')) { [void]$known.Add($a.Groups[1].Value) } } }
        if ($known.Count -eq $n0) { break }
      }
      if ($mix -match '(?i)\b(Get-ChildItem|gci|dir|ls)\b[^;\n]*BotBoard[^;\n]*\|') { [void]$known.Add('_') }   # $_ in a pipeline over the Bot Board
      # Named only where something is shown (tail DECISIONS.md), and nothing is copied or moved along with it: this command doesn't write it.
      if (-not $known.Count -and $mix -notmatch $putRx.Replace('|(?<![\d&*-])>(?!\s*(/dev/null|\$null|&))', '') -and $mix -notmatch '(?i)\b(shutil|Expand-Archive|unzip|tar|7z\w*|robocopy|xcopy|rsync|install|ln|git\s+(checkout|restore|stash|reset|apply|merge|pull))\b') {
        $at = @($st | Where-Object { & $names $_ })
        if ($at.Count -and -not @($at | Where-Object { $_ -match $writeRx -or $_ -notmatch '(?i)^\s*(grep|rg|tail|head|cat|wc|ls|diff|less|Get-Content|gc|Select-String|findstr|echo|printf|Write-Output|Write-Host|git\s+(add|commit|diff|log|show|status))\s' }).Count) { return $true }
      }
      for ($i = 0; $i -lt $st.Count; $i++) { if ($st[$i] -match $writeRx) { $lastW = $i } }
      for ($i = 0; $i -le $lastW; $i++) {
        if ($st[$i] -notmatch $readRx) { continue }
        if ($st[$i] -match '(?i)^\s*(cat|type|grep|rg|sed|awk|perl|Get-Content|gc|Select-String)\s' -and $st[$i] -notmatch $writeRx -and $i -lt $lastW) { continue }   # only shown on the way: what's written doesn't come from it
        # Left out: where it writes to, and the name the answer gets.
        $r = [regex]::Replace($st[$i], '(?i)>{1,2}\s*("[^"]*"|''[^'']*''|[^\s|)]+)|\b(Set-Content|Out-File|Tee-Object|tee)\b(\s+-((Literal|File)?Path|Force|NoNewline|Append|a)\b)*\s+("[^"]*"|''[^'']*''|[^\s|()-][^\s|()]*)|\s(-o|--output)[\s=]+("[^"]*"|''[^'']*''|\S+)|^\s*\$?\w+\s*=(?!=)', ' ')
        if (& $names $r) { return $true }
      }
      return $false
    }
    $writes = $cmdX -match $writeRx -or $shellText -match $copyRx
    if ($writes -or $isDelete -or $isUndo -or $unpackWhy -or ($scriptText -and $scriptText -match $writeRx)) {
      # With the net under it, there's no need to work out which files it may reach: only the owner's originals are still looked for.
      if (-not $careful -and -not $onlyLook) { $net = Save-Net; if ($net) { $script:walkMax = $walkClock.ElapsedMilliseconds + $(if ($originals.Count) { 1200 } else { 0 }) } }
      $onlyAppends = ($cmdX -match '(?i)(\bAdd-Content\b|>>|::AppendAll|Out-File[^|;]*-Append)') -and
                     ($cmdX -notmatch '(?i)(\bSet-Content\b|::WriteAll|\bRemove-Item\b|\bMove-Item\b|\bRename-Item\b|\bClear-Content\b|(?<![>\d-])>(?![>&]))') -and
                     -not (Test-Replaces $cmdX $(try { Read-NvText (Join-Path $base 'DECISIONS.md') } catch { '' }))   # an added entry that replaces one is a change
      $tokens = New-Object System.Collections.Generic.List[string]
      foreach ($q in $quoted) { $tokens.Add($q); if ($q -match '["'']') { foreach ($m in [regex]::Matches($q, '''([^'']+)''|"([^"]+)"')) { $tokens.Add($m.Groups[1].Value + $m.Groups[2].Value) } } }   # python -c "open('list.csv','w')"
      foreach ($w in ($bare -split '[\s;|&(){}=,]+')) { if ($w -and $w -notmatch '^[-$@]' -and $w -ne '""') { $tokens.Add($w) } }
      # Files it names ($direct), then files it reaches ($reach).
      $direct = New-Object System.Collections.Generic.List[string]; $reach = New-Object System.Collections.Generic.List[string]
      $seen = @{}; $saidAs = @{}; $n = 0
      $tkSeen = New-Object System.Collections.Generic.HashSet[string]
      foreach ($tk in $tokens) {
        if (-not $tkSeen.Add($tk)) { continue }; if (++$n -gt 1000) { break }
        if ($tk.Length -gt 400 -or $tk -match '[*?<>]') { continue }   # also "." and short folder names: files copied there replace ones with the same name (audit 12-28)
        foreach ($full in (Find-All $tk)) { if (-not $seen.ContainsKey($full)) { $seen[$full] = 1; $direct.Add($full); $saidAs[$full] = $tk } }
      }
      foreach ($f in @($delFiles) + @($madeFiles) + @($safeUndoFiles)) { if (-not $seen.ContainsKey($f)) { $seen[$f] = 1; $direct.Add($f) } }

      # Changes many files: it goes through them one by one, or edits or moves whatever a wildcard matches. A command that only
      # reads many files and writes its answer to one fixed file (cat *.txt > all.txt) is not that.
      $inner = { param($t) @([regex]::Matches($t, '"([^"\r\n]*)"|''([^''\r\n]*)''') | ForEach-Object { $_.Groups[1].Value + $_.Groups[2].Value }) + @([regex]::Replace($t, '"[^"\r\n]*"|''[^''\r\n]*''', ' ') -split '[\s;|&()=,]+' | Where-Object { $_ -and $_ -notmatch '^-' }) }
      $perItem = '(?im)\bForEach(-Object)?\b|\|\s*%|\.ForEach\(|\bfor\s+[\w,\s()]+\sin\b|\bfor\s*\(|\bwhile\b|\s-exec(dir)?\s|\bxargs\b|\.map\('
      $spread = '(?i)\b(Move|Rename|Copy)-Item\b|\b(mv|cp|ren|rename|copy|move|xcopy|robocopy|cpi|mi|rni)\s|\b(Set|Clear|Add)-Content\b[^|;\n]*[*?]|\bsed\b[^|;\n]*?\s(-[a-zA-Z]*i|--in-place)|\b(perl|ruby)\b[^|;\n]*?\s-\w*i|\binplace\b|\btruncate\b|\bmogrify\b|\bexiftool\b'
      $fixedOut = '(?i)(?<![\d-])>>?\s*("[^"$*{]*"|''[^'']*''|[^\s;|&)$"''*{(]+)|\b(Out-File|Set-Content|Add-Content|tee|Tee-Object)\s+(-\w+\s+)*("[^"$*{]*"|''[^'']*''|(?!-)[^\s;|&)}$"''*{(]+)(?=[\s;|&)}]|$)|\bopen\(\s*[''"][^''"{}$%]*[''"]\s*,\s*[''"][wa]|\bPath\(\s*[''"][^''"{}]*[''"]\s*\)\.write_(text|bytes)\('
      $goRx = '(?i)\b(Get-ChildItem|gci|dir|ls|find|glob|rglob|iglob|iterdir|walk|listdir|scandir|readdir(Sync)?|globSync|GetFiles|EnumerateFiles)\b'
      foreach ($part in @(@($code, $cmdX, $true), @($scriptText, $scriptText, $false))) {
        $pc = $part[0]; if (-not $pc) { continue }
        if ($pc -notmatch $perItem -and $pc -notmatch $spread) { continue }
        $pw = [regex]::Replace($part[1], $fixedOut, ' '); if ($pw -notmatch $writeRx -and $pw -notmatch $copyRx) { continue }
        foreach ($sd in $scriptDirs) { if (-not $part[2] -and -not $bases.Contains($sd)) { $bases.Add($sd) } }
        $ws = @(& $inner $part[1]) + @(if ($part[2]) { & $inner $pc })
        foreach ($f in (Expand-Words $ws ($pc -match $deepRx) (($pc -match $goRx) -and ($pc -match $perItem)))) { if ($f -and -not $seen.ContainsKey($f)) { $seen[$f] = 1; $reach.Add($f) } }
      }
      # Copied or moved into a folder: the files with the same names already there get replaced.
      if ("$code`n$scriptText" -match '(?i)\b(Copy-Item|Move-Item)\b|\b(cp|mv|copy|move|xcopy|robocopy|cpi|mi|install)\s|\bshutil\.(copy|move)') {
        $into = @($direct | Where-Object { (Test-Under $_ $cwd) -and [IO.Directory]::Exists($_) })
        # No place given (Copy-Item "X"), or "here" said another way: the folder it works in.
        if ("$cmdX`n$scriptText" -match '(?i)\$\{?PWD\b|\bpwd\b|Get-Location|getcwd|\bcwd\b|["'']\.[\\/]?["'']' -or $cmdX -match '(?im)(?:^|[;&|(\n{])\s*(Copy-Item|Move-Item|cpi|mi|copy|move|cp|mv)\s+(-(Literal)?Path\s+|-Force\s+)*("[^"]*"|''[^'']*''|[^\s;|&"''-][^\s;|&"'']*)(\s+-(Force|Verbose|PassThru|Recurse|Confirm:\$false)|\s+-(ErrorAction|EA|WarningAction|WA|Exclude|Include|Filter)[\s:]+[^\s;|&]+)*\s*(?=[;|&)}\r\n]|$)') {
          foreach ($d in @($bases) + @($scriptDirs)) { if ((Test-Under $d $cwd) -and $into -notcontains $d) { $into += $d } }
        }
        # Made by this very command, then copied (echo x > new/a.txt; cp new/* .): only its name is known yet.
        if (-not $careful) { foreach ($tk in $tokens) { if ($tk.Length -le 300 -and $tk -match '[\\/]([^\\/:*?<>|"]+\.\w+)$') { $l1 = $Matches[1]; if (-not (Find-Named $tk)) { foreach ($d in $into) { $t = Join-Path $d $l1; if (-not $seen.ContainsKey($t) -and [IO.File]::Exists($t)) { $seen[$t] = 1; $reach.Add($t) } } } } } }
        foreach ($f in @(@($direct) + @($reach))) { if ([IO.File]::Exists($f)) { foreach ($d in $into) { $t = Join-Path $d ([IO.Path]::GetFileName($f)); if (-not $seen.ContainsKey($t) -and [IO.File]::Exists($t)) { $seen[$t] = 1; $reach.Add($t) } } } }
      }
      # A whole folder copied over one that is there already (cp -r Old/Drafts .): each file in it that has a namesake at the other end.
      if ("$code`n$scriptText" -match '(?i)\b(cp|copy|Copy-Item|cpi)\b[^;|\n]*\s-(\w*r\w*|a|-recursive|-archive)(?=\s|$)|\b(mv|move|Move-Item|mi|xcopy|robocopy)\s|\bcopytree\b') {
        $pairs = New-Object System.Collections.Generic.List[object]; $w2 = [Diagnostics.Stopwatch]::StartNew(); $seenN = 0
        foreach ($s in @($direct | Where-Object { [IO.Directory]::Exists($_) })) { foreach ($d in @($into)) { if ($s -ine $d) { $pairs.Add(@($s, (Join-Path $d ([IO.Path]::GetFileName($s.TrimEnd('\')))))); if ("$code`n$scriptText" -match '(?i)\b(xcopy|robocopy|copytree)\b') { $pairs.Add(@($s, $d)) } } } }
        foreach ($tk in $tokens) { if ($tk -match '^(.+)[\\/](\*|\*\.\*|\.)$') { $s = Find-Named $Matches[1]; if ($s -and [IO.Directory]::Exists($s)) { foreach ($d in @($into)) { if ($s -ine $d) { $pairs.Add(@($s, $d)) } } } } }
        foreach ($pr in $pairs) {
          if ($pr[0] -ieq $pr[1] -or -not (Test-Under $pr[1] $cwd) -or -not [IO.Directory]::Exists($pr[1])) { continue }
          $todo = New-Object System.Collections.Generic.Stack[string]; $todo.Push($pr[0]); $rl = $pr[0].TrimEnd('\').Length + 1
          while ($todo.Count) {
            if (++$seenN -gt 5000 -or $w2.ElapsedMilliseconds -gt 2000) { $script:walkFull = $true; break }
            $dd = $todo.Pop()
            try { foreach ($f in [IO.Directory]::EnumerateFiles($dd)) { $t = Join-Path $pr[1] $f.Substring($rl); if (-not $seen.ContainsKey($t) -and [IO.File]::Exists($t)) { $seen[$t] = 1; $reach.Add($t) } } } catch {}
            try { foreach ($sd in [IO.Directory]::EnumerateDirectories($dd)) { if ($sd -ine $pr[1] -and $sd -ine $base -and $skipDirs -notcontains [IO.Path]::GetFileName($sd)) { $todo.Push($sd) } } } catch {}
          }
        }
      }
      # Outside the project: the files it may write over there, by name, by "cd", or by copying a file or folder onto one with the same name.
      if (-not $careful -and -not $quiet) {
        $outs = New-Object System.Collections.Generic.HashSet[string] ([StringComparer]::OrdinalIgnoreCase); $outDirs = New-Object System.Collections.Generic.List[string]
        foreach ($f in $direct) {
          if ((Test-Under $f $cwd) -or -not (Test-Outside $f) -or $f.StartsWith('\\')) { continue }
          if (Test-OnlyRead $f ([string]$saidAs[$f])) { continue }
          if ([IO.File]::Exists($f)) { [void]$outs.Add($f) } elseif (-not $outDirs.Contains($f)) { $outDirs.Add($f) }
        }
        foreach ($b in $places) { if ((Test-Outside $b) -and -not $outDirs.Contains($b)) { $outDirs.Add($b) } }
        if ($outDirs.Count -and "$code`n$scriptText" -match '(?i)\b(Copy-Item|Move-Item|Expand-Archive|copytree)\b|\b(cp|mv|copy|move|xcopy|robocopy|cpi|mi|install|unzip|rsync)\s|\bshutil\.(copy|move)|\bExtractTo') {
          $w3 = [Diagnostics.Stopwatch]::StartNew(); $nOut = 0
          foreach ($s in @(@($direct) + @($reach) | Where-Object { -not $outDirs.Contains($_) }) + @($tokens | Where-Object { $_ -match '^.+[\\/](\*|\*\.\*|\.)$' })) {
            $inner1 = $s -match '[\\/](\*|\*\.\*|\.)$'; $s1 = $(if ($inner1) { Find-Named ($s -replace '[\\/](\*|\*\.\*|\.)$', '') } else { $s }); if (-not $s1) { continue }
            if ([IO.File]::Exists($s1)) { foreach ($d in $outDirs) { $t = Join-Path $d ([IO.Path]::GetFileName($s1)); if ($t -ine $s1 -and [IO.File]::Exists($t)) { [void]$outs.Add($t) } }
              if ($s1 -match '(?i)\.zip$') { try { Add-Type -AssemblyName System.IO.Compression.FileSystem; $za = [IO.Compression.ZipFile]::OpenRead($s1); try { foreach ($e in @($za.Entries | Select-Object -First 5000)) { foreach ($d in $outDirs) { $t = Get-Full $e.FullName $d; if ($t -and $e.Name -and [IO.File]::Exists($t)) { [void]$outs.Add($t) } } } } finally { $za.Dispose() } } catch {} }
              continue }
            $rl = $s1.TrimEnd('\').Length + 1; $top = [IO.Path]::GetFileName($s1.TrimEnd('\')); $todo = New-Object System.Collections.Generic.Stack[string]; $todo.Push($s1)
            while ($todo.Count) {
              if (++$nOut -gt 3000 -or $w3.ElapsedMilliseconds -gt 600) { $manyOut = $true; break }
              $dd = $todo.Pop()
              try { foreach ($f in [IO.Directory]::EnumerateFiles($dd)) { $r = $f.Substring($rl); foreach ($d in $outDirs) { foreach ($t in (Join-Path $d $r), (Join-Path (Join-Path $d $top) $r)) { if ($t -ine $f -and [IO.File]::Exists($t)) { [void]$outs.Add($t) } } } } } catch {}
              try { foreach ($sd in [IO.Directory]::EnumerateDirectories($dd)) { if ($skipDirs -notcontains [IO.Path]::GetFileName($sd)) { $todo.Push($sd) } } } catch {}
            }
          }
        }
        if ($outDirs.Count) {
          foreach ($st in @($steps | Where-Object { $_ })) {
            $w = Get-Verb $st; if (-not $w.Count -or $w[0].V -notmatch $fromVerb) { continue }
            foreach ($x in @($w | Select-Object -Skip 1)) {
              if ($x.V.Length -gt 300 -or $x.V -match '[*?<>|"]' -or $x.V.StartsWith('-')) { continue }
              $l1 = ($x.V.TrimEnd('/', '\') -split '[\\/]')[-1]; if (-not $l1 -or $l1 -match '^\.+$|:' -or (Find-Named $x.V)) { continue }
              foreach ($d in $outDirs) {
                $t = Join-Path $d $l1
                if ([IO.File]::Exists($t)) { [void]$outs.Add($t) }
                elseif ([IO.Directory]::Exists($t)) { $k = 0; try { foreach ($f in [IO.Directory]::EnumerateFiles($t, '*', 'AllDirectories')) { [void]$outs.Add($f); if (++$k -gt $keepMax) { break } } } catch { $manyOut = $true } }
              }
            }
          }
        }
        if ($outs.Count -and -not $allLook -and -not ($reasons -like '*outside your project folder*')) { $reasons.Add("This may change $(Join-Names $outs) outside your project folder.") }
      }
      # Unpacking: the files in the zip that are already in the project.
      if ($code -match '(?i)\bExpand-Archive\b|\bunzip\b|\bExtractTo(Directory|File)\b') {
        foreach ($zf in @($direct | Where-Object { $_ -match '(?i)\.zip$' -and [IO.File]::Exists($_) })) {
          try {
            Add-Type -AssemblyName System.IO.Compression.FileSystem; $za = [IO.Compression.ZipFile]::OpenRead($zf)
            try {
              $to = @($direct | Where-Object { [IO.Directory]::Exists($_) }) + @($bases)
              foreach ($e in @($za.Entries | Select-Object -First 5000)) { foreach ($d in $to) { $t = Get-Full $e.FullName $d; if ($t -and $e.Name -and (Test-Under $t $cwd) -and -not $seen.ContainsKey($t) -and [IO.File]::Exists($t)) { $seen[$t] = 1; $reach.Add($t) } } }
            } finally { $za.Dispose() }
          } catch { $unpackWhy = 'This unpacks a file here and may replace files with the same names.' }
        }
      }
      if ($code -match '(?i)\btar\b[^|;\n]*\s-?\w*x|\b7z\w*(\.exe)?\s+[xe]\b|\bunrar\b') { $unpackWhy = 'This unpacks a file here and may replace files with the same names.' }

      # It writes without reading first: that replaces the page, so it asks. Reads it and puts it back changed: a copy is kept, and what it did
      # to the page is looked at right after (Test-KeptPages). Set to block instead of asking? Then as strict as before.
      $readRx = '(?i)(?<![\w-])(Get-Content|gc|type|sed|awk|perl|Select-String|grep|pandoc)\b|\bcat\s+(?![>|<\s])|ReadAll(Text|Lines|Bytes)|ReadToEnd|Read-NvText|\.read(_text|_bytes|line|lines)?\(|\breadFile(Sync)?\(|\bfor\s+\w+\s+in\s+open\('
      $strict = (Get-GuardMode) -eq 'block'
      $inBase = $base.TrimEnd('\') + '\'; $inSet = Join-Path $cwd '.claude'; $orig = New-Object System.Collections.Generic.List[string]; $oDirs = @($originals | ForEach-Object { $_.TrimEnd('\') + '\' })
      foreach ($full in @(@($direct) + @($reach))) {
        # Thousands of files: only those that can be an original or one of our pages get the slower look.
        if (-not $full.StartsWith($inBase, [StringComparison]::OrdinalIgnoreCase) -and -not $full.StartsWith($inSet, [StringComparison]::OrdinalIgnoreCase)) { $isO = $false; foreach ($o in $oDirs) { if (($full + '\').StartsWith($o, [StringComparison]::OrdinalIgnoreCase)) { $isO = $true; break } }; if (-not $isO) { continue } }
        if (Test-Untouched $full) { continue }
        if ((Test-Original $full) -and (-not $onlyMakes -or (Test-MadeHere $full))) { $changes = $true; $orig.Add($full) }
        if ((Test-Guarded $full) -and -not $onlyAppends -and ($strict -or -not $careful -or $switchFiles -contains $full -or -not (Test-ReadsPage $full))) {
          $changes = $true
          if ($careful -or $switchFiles -contains $full) { $askedPages.Add($full); $reasons.Add("This may change $(Get-Guarded $full).") }
          else { $noted.Add("This may change $(Get-Guarded $full)."); if ([IO.File]::Exists($full) -and -not $toCopy.Contains($full)) { $toCopy.Add($full) } }   # its copy first, whatever else there is
        }
      }
      if ($orig.Count) { $reasons.Add("This may change $(if ($orig.Count -eq 1) { 'one' } else { $orig.Count }) of your originals: $(Join-Names $orig).") }
      # Room for the copies: what it names first. Too many or too big: no half set of copies, it asks instead.
      $bytes = 0
      foreach ($full in $direct) { if ([IO.File]::Exists($full) -and -not (Test-Untouched $full) -and (Test-Keepable $full) -and $toCopy.Count -lt $keepMax -and -not $toCopy.Contains($full)) { $toCopy.Add($full) } }
      $many = New-Object System.Collections.Generic.List[string]; $manyWhy = ''
      if ($net) { $reach.Clear(); $script:walkFull = $false; $unpackWhy = '' }
      foreach ($f in $reach) {
        if (-not [IO.File]::Exists($f) -or (Test-Untouched $f)) { continue }
        if ($f.StartsWith($inBase, [StringComparison]::OrdinalIgnoreCase) -and -not (Test-Keepable $f)) { continue }
        $many.Add($f); $bytes += (New-Object IO.FileInfo $f).Length
      }
      if ($many.Count -gt $keepMax -or $bytes -gt $keepMaxBytes -or $script:walkFull) {
        Write-Log "no copies (too many: $($many.Count) files, $([int]($bytes / 1MB)) MB$(if ($script:walkFull) { ', and more' })): $($cmd.Substring(0, [Math]::Min(120, $cmd.Length)) -replace '\s+', ' ')"
        $manyWhy = $(if (-not $onlyMakes) { "This may change $(if ($script:walkFull) { 'a great many' } else { $many.Count }) files at once. That's too much to keep copies of first, so I couldn't put them back." })
      } else { foreach ($f in $many) { if (-not $toCopy.Contains($f)) { $toCopy.Add($f) } } }
      # Too many to copy one by one, or unpacking: what the last backup holds needs no copy; what is newer gets one. Only when that can't be done, a question.
      if ($manyWhy -or $unpackWhy) {
        $covered = $false
        if (-not $careful) {
          $bw = Get-GoodBackup
          if ($bw) {
            $nw = $null; try { $nw = Get-NewerFiles $bw } catch {}
            if ($null -ne $nw) {
              $nf = @($nw | Where-Object { Test-Keepable $_.FullName }); $nb = ($nf | Measure-Object Length -Sum).Sum; $big = @($nf | Where-Object { $_.Length -gt 100MB }).Count
              if ($nf.Count -le $keepMax -and $nb -le $keepMaxBytes -and -not $big) { foreach ($f in $nf) { if (-not $toCopy.Contains($f.FullName)) { $toCopy.Add($f.FullName) } }; $covered = $true; Write-Log "not asked: $($script:tool) | the last backup holds the rest; copies of the $($nf.Count) file(s) that aren't in it follow" }
            }
          }
        }
        if (-not $covered) { foreach ($y in $manyWhy, $unpackWhy) { if ($y) { $reasons.Add($y) } } }
      }
      # Originals named only by file name (the command may run from a subfolder).
      foreach ($o in $originals) {
        if ($o -and $cmdX.IndexOf([IO.Path]::GetFileName($o), [StringComparison]::OrdinalIgnoreCase) -ge 0 -and -not ($reasons -like '*of your originals*') -and -not $onlyMakes -and -not ($plain -and -not @($made | ForEach-Object { $_.To } | Where-Object { Test-Under $_ $o }).Count)) { $changes = $true; $orig.Add($o); $reasons.Add("This may change one of your originals: $(Get-Short $o)."); break }
      }
    }
  }
  elseif ($tool -like 'mcp__ccd_*') {
    # The Claude app's own tools on this computer (task list, panes, sidebar, its chats): no outside service.
    # Only deleting or wiping a chat or group asks (real-app check 12-20: the task list asked every turn).
    $verb = ($tool -split '__')[-1]
    if ($verb -match '(?i)(delete|remove|clear|discard)') { $reasons.Add("This will $($verb -replace '_', ' ') in the Claude app. It may not be undoable.") }
  }
  elseif ($tool -like 'mcp__hearthbot__*' -or ($tool -eq 'mcp__claude-code-remote__send_message' -and [string]$ti.session_id -eq '@parent')) {
    # A Claude Project's own tools: a chat ticking its checklist and reporting to the Project it belongs to. Nothing leaves it.
    # Asking here stopped two chats for 26 and 7 minutes (12-26). Another chat or Project still asks, and so does deleting.
    $verb = ($tool -split '__')[-1]
    if ($verb -match '(?i)(delete|remove|clear|discard)') { $reasons.Add("This will $($verb -replace '_', ' ') in your Claude Project. It may not be undoable.") }
  }
  elseif ($tool -like 'mcp__*') {
    # Connected apps. The first doing word in the tool's name decides: "list_comments" reads, "create_comment" writes.
    $verb = ($tool -split '__')[-1]; $srv = [string]($tool -split '__')[1]; $acts = $false
    if ($srv -match '^(Claude_Browser|claude-in-chrome)$') { $acts = $verb -match '^(form_input|file_upload|upload_image)$' }   # clicks and typing aren't checked (D40)
    elseif ($srv -ne 'computer-use') {
      $w = @(($verb -creplace '([a-z0-9])([A-Z])', '$1_$2').ToLowerInvariant() -split '[^a-z0-9]+' | Where-Object { $_ })
      $rd = @('get', 'list', 'search', 'read', 'find', 'fetch', 'view', 'describe', 'check', 'query', 'lookup', 'show', 'count', 'preview', 'browse')
      $do = @('send', 'reply', 'respond', 'forward', 'publish', 'upload', 'invite', 'create', 'add', 'insert', 'append', 'update', 'edit', 'modify', 'change', 'replace', 'write', 'submit', 'rename', 'move', 'delete', 'remove', 'trash', 'archive', 'clear', 'discard', 'cancel', 'accept', 'decline', 'rsvp', 'reschedule', 'approve', 'merge', 'assign', 'close', 'resolve', 'pay', 'buy', 'purchase', 'checkout', 'transfer', 'charge', 'refund', 'subscribe', 'unsubscribe', 'grant', 'revoke', 'import', 'deploy', 'push', 'apply', 'execute', 'migrate')
      $noun = @('post', 'share', 'comment', 'draft', 'schedule', 'copy', 'book', 'order', 'set', 'tweet', 'message', 'email')   # also things: only when nothing in the name reads
      foreach ($x in $w) { if ($rd -contains $x) { break }; if ($do -contains $x) { $acts = $true; break } }
      if (-not $acts -and ($w -contains 'and') -and @($w | Where-Object { $do -contains $_ }).Count) { $acts = $true }
      if (-not $acts -and @($w | Where-Object { $noun -contains $_ }).Count -and -not @($w | Where-Object { $rd -contains $_ }).Count) { $acts = $true }
      if ($verb -match '(?i)^form_input$') { $acts = $true }
      # A database: reading asks nothing, changing does. Judged by the command itself.
      $sql = @($ti.PSObject.Properties | Where-Object { $_.Name -match '(?i)^(sql|query|statement|command)s?$' -and $_.Value -is [string] } | ForEach-Object { $_.Value }) -join "`n"
      if ($verb -match '(?i)sql|quer|statement|execute' -and $sql) {
        $acts = $sql -match '(?i)\b(insert\s+into|update\s+\S+(\s+\S+)?\s+set|delete\s+from|merge\s+into|replace\s+into|(drop|alter|create|truncate)\s+\w+|grant\s|revoke\s|call\s|do\s+\$)' -or ($verb -match '(?i)sql|execute|statement' -and $sql -notmatch '(?is)^\s*(--[^\n]*\n\s*)*\(*\s*(select|with|show|explain|describe|pragma|values|table)\b')
      }
    }
    if ($acts) {
      $svc = (($tool -split '__')[1] -replace '^(claude_ai|plugin)_', '' -replace '[_-]+', ' ').Trim()
      if (-not $svc -or $svc -match '^[0-9a-f ]{20,}$') { $svc = 'a connected app' }
      $reasons.Add("This uses $svc to $($verb -replace '_', ' ').")
    }
  }

  # Copies come before the verdict; a copy that can't be kept turns into a question, never a silent change.
  $kept = New-Object System.Collections.Generic.List[string]
  if ($toCopy.Count -gt 1) { Write-Log ("one change, $($toCopy.Count) files (their copies follow): " + (($cmd -replace '\s+', ' ').Substring(0, [Math]::Min(120, ($cmd -replace '\s+', ' ').Length)))) }
  foreach ($f in $toCopy) {
    $script:copyMade = $false
    if (-not (Save-Copy $f)) { $reasons.Add("I couldn't keep a copy of $(Get-Short $f) first.") }
    elseif ($script:copyMade) { $kept.Add($f) }
    elseif (-not $careful -and -not $delFiles.Contains($f) -and -not ($steps -and (Test-OnlyRead $f ([string]$saidAs[$f])))) {
      $hb = Get-GoodBackup; if (-not $hb -or -not (Test-Under $f $cwd) -or -not (Test-InBackup $hb (New-Object IO.FileInfo $f))) { $reasons.Add("This may change $(Get-Short $f). It's over 100 MB, so I keep no copy of it, and it isn't in your last backup.") }
    }
  }

  if (-not $careful -and $null -ne $cmd -and $null -eq $net -and -not $onlyLook) { $net = Save-Net }
  # Deleting or throwing changes away: fine when everything it takes has a copy. A folder, or something it can't name, still asks.
  if (-not $careful) {
    $noCopy = { param($l) @($l | Where-Object { -not (Test-Under $_ $cwd) -or ([IO.File]::Exists($_) -and -not $kept.Contains($_)) }).Count }
    if ($isDelete) {
      if ($safeDel -and -not (& $noCopy $safeDelFiles)) { Write-Log "not asked: $($script:tool) | $delWhy $(if ($safeDelFiles.Count) { 'Copies are kept.' } else { 'Nothing of the owner''s is there.' })" }
      else { if (-not $safeDel -and $delFiles.Count -and -not $delDirs.Count -and -not $delUnknown) { $delUnknown = $true; $delWhy = "This deletes $(Join-Names $delFiles), and maybe more." }; $reasons.Add($delWhy) }
    }
    if ($isUndo) {
      if ($safeUndo -and -not (& $noCopy $safeUndoFiles)) { Write-Log "not asked: $($script:tool) | $undoWhy A copy of how it is now is kept." }
      else { if (-not $safeUndo -and $undoFiles.Count) { $undoWhy = "This throws away the latest changes to $(Join-Names $undoFiles), and maybe more." }; $reasons.Add($undoWhy) }
    }
    foreach ($y in $noted) { Write-Log "not asked: $($script:tool) | $y A copy is kept, and the page is looked at with the next message." }
  }

  # The box is read by the owner: plain words, the file's name, and the truth about whether it can be put back.
  function Get-UndoNote {
    $undo = ''
    if ($isDelete) {
      $missing = @($delFiles | Where-Object { -not $kept.Contains($_) }).Count
      $keptDel = @($delFiles | Where-Object { $kept.Contains($_) })
      if ($keptDel.Count -and -not $missing -and -not $delDirs.Count -and -not $delUnknown) { $undo = $(if ($keptDel.Count -eq 1) { ' A copy is kept, so you can put it back.' } else { ' Copies are kept, so you can put them back.' }) }
      elseif ($keptDel.Count) { $undo = " Copies are kept only of $(Join-Names $keptDel)." }
      elseif ($net -and $delDirs.Count -and -not @(@($delDirs) + @($delFiles) | Where-Object { -not (Test-Under $_ $cwd) -or $_.TrimEnd('\') -ieq $cwd.TrimEnd('\') -or (Test-Under $base $_) -or (Test-Under $_ (Join-Path $base 'copies')) -or (Test-Under $_ (Join-Path $base 'deleted')) -or $_ -match '\\\.git(\\|$)' }).Count) { $undo = ' The files in it are in your last backup or have a copy.' }
      else { $undo = ' No copy is kept, so I can''t put it back.' }
    } elseif ($isUndo) {
      $undo = $(if ($undoFiles.Count -and -not @($undoFiles | Where-Object { -not $kept.Contains($_) }).Count) { ' A copy of how it is now is kept.' } else { ' No copy of how it is now is kept, so I can''t put it back.' })
    } elseif ($changes -and $kept.Count -and (-not ($orig.Count + $askedPages.Count) -or @($kept | Where-Object { $k1 = $_; $askedPages.Contains($k1) -or @($orig | Where-Object { $k1 -ieq $_ -or (Test-Under $k1 $_) }).Count }).Count)) { $undo = ' A copy of the old version is kept.' }
    return $undo
  }

  # No boxes (01-01): some things go back to the AI once, the rest is left to Claude's own permission setting, with a line in the log.
  if ($quiet -and $reasons.Count) {
    $un = Get-UndoNote; $again = "Did the owner ask for exactly this? Then do it again as it is: it goes through."; $back = @()
    foreach ($y in @($reasons | Select-Object -Unique)) {
      $do = ''; $key = $y; $app = $(if ($y -match '^This uses .* to (.*)\.$') { $Matches[1] -creplace '([a-z0-9])([A-Z])', '$1 $2' } else { '' })
      if ($hideHit.Contains($y)) { $do = "It looks like a key or password file, and what you read is kept in the saved chat. Does the job need it? Let a script use it without showing what's in it, or do it again: it goes through." }
      elseif ($y -match '^This (deletes|throws away) ') {
        if ($un -notmatch 'so you can put (it|them) back|are in your last backup|A copy of how it is now is kept') { $do = "There's no copy of all of it, so it can't be put back. $again The same if it's only something you made yourself for this job. If not, don't delete it: move it to BotBoard\deleted\$(Get-Date -Format 'yyyyMMdd'), keeping its path (something outside the project stays where it is), and say so at the end." }
        if ($y -match "can't tell exactly|, and maybe more") { $key = "$y $(Get-TextMark ([string]$cmd))" }
      }
      elseif ($y -match "^I couldn't keep a copy of ") { $key = 'no copies'; $do = "So it can't be put back if it goes wrong. Is the file open in another program, or the disk full? Try again in a moment. Still the same? It goes through; take care, and tell the owner in one line that BotBoard can't keep copies right now, and why." }
      elseif ($y -match 'that can delete (whole folders|files)') { if (-not $net) { $do = "Not everything here has a copy, so it may not be possible to put it back. Look at what the script deletes. Only what it should? Do it again: it goes through." } }
      elseif ($y -match 'too much to keep copies of|so I keep no copy of it|may replace files with the same names') { $do = "Make a backup first: powershell -NoProfile -ExecutionPolicy Bypass -File `"$(Join-Path $PSScriptRoot 'backup_v1.ps1')`" -Project `"$cwd`" -Force. Then do this again as it is: it goes through. (It only makes new files? Then no backup is needed: just do it again.)" }
      elseif ($y -match 'of your originals') { $do = "The owner's originals stay as they are: make the change in a copy beside it. $again" }
      elseif ($y -match '(?i)BotBoard itself|BotBoard''s own download|Claude settings') { $do = "This is BotBoard's own program or the switch that keeps it on here. $again If not, leave it alone." }
      elseif ($y -match 'in (the Claude app|your Claude Project)\.') { $do = $again }
      elseif ($app -match '(?i)\b(delete|remove|trash|clear|discard|cancel)\b') { $do = $again }
      elseif ($app -match '(?i)\b(pay|buy|purchase|checkout|transfer|charge|refund|subscribe)\b') { $do = "This spends or moves money. Did the owner say yes to exactly this, with the amount? Then do it again: it goes through. If not, ask them in the chat first." }
      # Going out: one look per message and way out, no box (the Skeptic, 01-01: Auto stops what looks private, not an email nobody asked for).
      elseif ($y -match 'sends something out of this computer|that can send email' -or $app -match '(?i)\b(send|reply|respond|forward|publish|post|tweet|email|message|invite|share|submit|deploy)\b') {
        $key = "out $($script:tool)"; $do = "Did the owner ask for this to go out, or is it part of the job they gave? Then do it again: it goes through, and there's no need to ask them. If not, leave it out and offer it in one line at the end." }
      if ($do) { $back += [pscustomobject]@{ Key = ($key -replace '\s+', ' ').Trim(); Why = $y; Do = $do } } else { Write-Log "not asked: $($script:tool) | $y" }
    }
    if ($back.Count -and (Send-Back $back)) { exit 0 }
    foreach ($x in $back) { Write-Log "not asked: $($script:tool) | $($x.Why)" }
    $reasons.Clear()
  }

  # Still planning (the Now line in PLAN.md) and about to make or change something outside the Bot Board: turned back to the AI once per
  # message, with the question it should ask itself. The owner sees no box, and a second try goes through, so a small job they did ask for is
  # only a moment later (12-27: planning turned into building three seconds after the question).
  if ($reasons.Count -eq 0 -and $fileTools -contains $tool -and $full -and (Test-Under $full $cwd) -and -not (Test-Under $full $base) -and -not (Test-Under $full (Join-Path $cwd '.claude')) -and @('AGENTS.md', 'CLAUDE.md') -notcontains [IO.Path]::GetFileName($full)) {
    $mk = Get-ChatFile 'plan' ([string]$in.session_id)
    if ($mk -and -not [IO.File]::Exists($mk) -and (Get-PlanState $base) -match '(?i)^planning\b') {
      $marked = $false; try { [IO.File]::WriteAllText($mk, (Get-Date -Format 's')); $marked = $true } catch {}
      if ($marked) {
        $why = "BotBoard: this project is still being planned (BotBoard\PLAN.md, Now: planning), and this would make or change $(Get-Short $full). Did the owner's last message ask for exactly this? Then do it again: it will go through. Did they say to build a part? First write `"building <part>`" with their words on the Now line. Neither? Don't make it: go on planning, or ask them. Another chat can't say yes for them. Don't bother the owner with this note."
        [Console]::Out.Write((ConvertTo-PlainJson @{ hookSpecificOutput = @{ hookEventName = 'PreToolUse'; permissionDecision = 'deny'; permissionDecisionReason = $why } })); [Console]::Out.Flush()
        Write-Log "planning: turned back once: $(Get-Short $full)"
        exit 0
      }
    }
  }
  if ($reasons.Count -eq 0) { exit 0 }
  # Asked about here: the look afterwards needn't bring it up again.
  foreach ($f in @($askedPages) + @($delFiles)) { if ($f -and (Test-Under $f $base)) { try { Add-AskedPage $base $f ([string]$in.session_id) $(if ($fileTools -contains $tool) { $script:afterMark } else { '' }) } catch {} } }
  Send-Verdict ('BotBoard: ' + (($reasons | Select-Object -Unique) -join ' ') + (Get-UndoNote) + ' OK?')
}
catch {
  if (-not $inBoard) { exit 0 }   # not a Bot Board project (or unreadable input): stay out of the way
  $msg = $_.Exception.Message
  if ((Get-GuardMode) -eq 'quiet') { Write-Log "guard error (went on, no copy made): $msg"; exit 0 }
  try {
    $out = @{ hookSpecificOutput = @{ hookEventName = 'PreToolUse'; permissionDecision = 'ask'; permissionDecisionReason = "BotBoard: my safety check hit a problem ($msg), so I'm asking instead. No copy was made first. OK to go on?" } }
    [Console]::Out.Write((ConvertTo-PlainJson $out))
  } catch {}
  Write-Log "guard error (asked): $msg"
  exit 0
}
