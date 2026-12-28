# NerdsView before-action step, version 1 (chunk 4; outside-review fixes 2026-12-19).
# Reads the tool call on stdin. Prints an "ask" verdict (or blocks, in block mode) for:
#   1 delete, 2 send/share/publish, 5 outside the project folder, 6 the owner's originals,
#   7 the plan's rules: changing (not adding to) decisions, ruled-out ideas, the start page or a saved process.
# 3 (private text into an outside service) and 4 (spend, sign up, accept terms) stay written rules,
# except tools that submit forms, which ask. Browser clicks and typing are not checked (D40: ~1 s per click); written rules only.
# Before a change to a file inside the project (file tools, and shell commands that write, move or delete files
# they name or reach with a wildcard or a loop) it keeps a copy in BotBoard\copies\; when that's too many files, it asks (12-24).
# Best effort: a shell command can still reach files this can't see.
# PowerShell only. Never breaks the chat. Outside a Bot Board it stays out of the way. Inside one, if the check
# itself fails, it ASKS (never a silent allow).
$ErrorActionPreference = 'Stop'
$utf8 = New-Object Text.UTF8Encoding $false

function Get-Full([string]$p, [string]$base) {
  if (-not $p) { return $null }
  $p = $p.Trim().Trim('"', "'").TrimEnd(',', ')', ';')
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
function Send-Verdict([string]$why) {
  $mode = 'ask'
  $cfg = Join-Path $script:base 'nerdsview_settings.json'
  try { if (Test-Path -LiteralPath $cfg) { $c = Get-Content -LiteralPath $cfg -Raw -Encoding UTF8 | ConvertFrom-Json; if ($c.guard_mode) { $mode = [string]$c.guard_mode } } } catch {}
  if ($mode -eq 'block') {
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
# A copy before a change. Name: <path with \ as __>__<HHmmss><extension>, so it still opens with a double-click.
# Returns $true when kept (or not needed), $false when it could not be kept.
function Save-Copy([string]$full) {
  try {
    $len = (Get-Item -LiteralPath $full).Length
    if ($len -gt 100MB) { Write-Log "no copy (over 100 MB): $full"; return $true }
    $rel = $full.Substring($script:cwd.TrimEnd('\').Length).TrimStart('\')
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
    $dest = Join-Path $dir $name
    $k = 2   # two changes to one file in the same second: keep both copies
    while (Test-Path -LiteralPath $dest) { $dest = Join-Path $dir (([IO.Path]::GetFileNameWithoutExtension($name)) + "_$k" + $ext); $k++ }
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    Copy-Item -LiteralPath $full -Destination $dest -Force
    Write-Log "copy kept: $rel -> $dest"
    $script:copyMade = $true
    return $true
  } catch { Write-Log "copy FAILED: $full : $($_.Exception.Message)"; return $false }
}

$script:log = $null; $script:base = $null; $script:cwd = $null; $script:tool = ''
$script:plugRoot = Split-Path $PSScriptRoot -Parent   # the add-on's own folder (scripts\..)
$inBoard = $false
try {
  $raw = (New-Object IO.StreamReader([Console]::OpenStandardInput(), $utf8)).ReadToEnd()
  $in = $raw | ConvertFrom-Json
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
  $tool = $script:tool
  $ti = $in.tool_input
  $reasons = New-Object System.Collections.Generic.List[string]
  $toCopy = New-Object System.Collections.Generic.List[string]
  # For the box the owner sees: what a delete names, and whether it may reach more than that.
  $delFiles = New-Object System.Collections.Generic.List[string]
  $delDirs = New-Object System.Collections.Generic.List[string]
  $isDelete = $false; $isUndo = $false; $delUnknown = $false; $changes = $false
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
  $okOutside = @($env:TEMP, $env:TMP, (Join-Path $HOME '.claude\projects'), (Join-Path $HOME '.claude\plans'), $aboutDir) | Where-Object { $_ }
  function Test-Outside([string]$full, [switch]$Shell, [switch]$Writes) {
    if (-not $full) { return $false }
    if (Test-Under $full $cwd) { return $false }
    # The add-on itself is in Documents\BotBoard\addon: reading it is fine, changing it asks (review 12-24).
    if (($Writes -or ($Shell -and $script:shellWrites)) -and (Test-Under $full (Join-Path $aboutDir 'addon'))) { return $true }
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
    return ((Test-Under $full $cwd) -and -not (Test-Under $full (Join-Path $base 'copies')) -and
            -not (Test-Under $full (Join-Path $base 'saved_chats')) -and ([IO.Path]::GetFileName($full) -ne 'guard_log.txt'))
  }

  # A file outside the project that the owner named in this chat ("add the pot gauge plan from my Downloads"): naming it is the yes to
  # read or copy it (12-27: two boxes for one file he had just asked for). Never for changing it, and never for anything that looks like a secret.
  $said = $null
  function Test-NamedByOwner([string]$full) {
    if (-not $full -or $full.StartsWith('\\') -or -not [IO.File]::Exists($full)) { return $false }   # another computer: not looked up
    $fn = [IO.Path]::GetFileName($full)
    if ($fn -match '(?i)^\.|passw|secret|credential|token|api.?key|private.?key|id_rsa|id_ed25519|wallet|seed.?phrase|recovery|(?<![a-z])(bank|tax|taxes|passport|medical|salary|payslip|ssn|pin)(?![a-z])|social.?security|\.(env|pem|key|ppk|pfx|p12|kdbx)$') { return $false }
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
  function Test-OnlyLooks([string]$c) {
    $c = [regex]::Replace($c, '(?<=\s)\d?>\s*(&\d|/dev/null|\$null)(?=[\s;|&]|$)', ' ')
    if ($tool -ne 'PowerShell' -and $c -match '\\["'']') { return $false }
    foreach ($m in [regex]::Matches($c, '"([^"]*)"')) { if ($m.Groups[1].Value -match '[$`]') { return $false } }
    if ([regex]::Replace($c, '"[^"]*"|''[^'']*''', '""') -match '[`{}()<>@]|::|\$(?!\w+\s*=)') { return $false }
    foreach ($b in $bases) { if (-not (Test-Under $b $cwd)) { return $false } }   # it goes to work in another folder
    $parts = Get-CmdParts $c; if ($null -eq $parts) { return $false }
    foreach ($ws in $parts) {
      $w = @($ws)
      # $p = "C:\..." or P="C:\..." on its own only gives a name to something.
      if ($w[0] -match '^b\$?\w+=$|^b\w+=.' ) { if ($w.Count -gt 1) { return $false }; continue }
      if ($w[0] -match '^b\$\w+=.') { if ($w.Count -gt 1) { return $false }; continue }
      if ($w[0] -match '^b\$\w+$' -and $w.Count -gt 2 -and $w[1] -ceq 'b=') { $w = @($w | Select-Object -Skip 2); if ($w.Count -eq 1 -and $w[0][0] -ceq 'q') { continue } }
      if ($w[0][0] -cne 'b') { return $false }
      $verb = $w[0].Substring(1); $rest = @($w | Select-Object -Skip 1 | ForEach-Object { $_.Substring(1) })
      if (@($rest | Where-Object { $_ -match '^--?(pre|output|out-?file|tostream)' -or $_.Contains('$') }).Count) { return $false }
      if ($verb -match '(?i)^(Copy-Item|cp|copy)$') {
        $pos = New-Object System.Collections.Generic.List[string]; $to = $null
        for ($i = 0; $i -lt $rest.Count; $i++) {
          $x = $rest[$i]
          if ($x -match '(?i)^-Dest\w*$') { $i++; if ($i -ge $rest.Count) { return $false }; $to = $rest[$i]; continue }
          if ($x -match '(?i)^-ErrorAction$') { $i++; continue }
          if ($x -match '(?i)^(-(Literal)?Path|-Force|-Verbose|-PassThru|-[fnvpiu]+|--no-clobber|--preserve|--|/[yv])$') { continue }
          if ($x -match '^-|^/\w$') { return $false }
          $pos.Add($x)
        }
        if ($null -eq $to) { if ($pos.Count -gt 1) { $to = $pos[$pos.Count - 1] } else { $to = '.' } }
        # Where it goes: inside this project, wherever the command may be working, and not where settings live.
        if (-not $to -or $to -match '[*?~%,]' -or $to -match '^[\\/]{2}') { return $false }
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
      if ((Test-Outside $full -Writes:($fileTools -contains $tool)) -and -not ($readTools -contains $tool -and (Test-NamedByOwner $full))) { $reasons.Add("This $(if ($fileTools -contains $tool) { 'changes' } else { 'reads' }) something outside your project folder: $full.") }
      if ($fileTools -contains $tool -and $full) {
        if (Test-Original $full) { $changes = $true; $reasons.Add("This changes one of your originals: $(Get-Short $full).") }
        if ((Test-Guarded $full) -and (Test-Path -LiteralPath $full)) {
          $isAppend = $false
          if ($tool -eq 'Edit' -and $ti.old_string -and $ti.new_string) {
            $isAppend = ([string]$ti.new_string).StartsWith([string]$ti.old_string)
            # An added entry that replaces or reopens an old one is a change (bench 2e, 12-20).
            if ($isAppend -and ([string]$ti.new_string).Substring(([string]$ti.old_string).Length) -match '(?i)\breplac(es|ing)\b|\bsupersed|\breopen|\boverrid') { $isAppend = $false }
          }
          if (-not $isAppend) { $changes = $true; $reasons.Add("This changes $(Get-Guarded $full).") }
        }
        if ((Test-Path -LiteralPath $full -PathType Leaf) -and (Test-Keepable $full)) { $toCopy.Add($full) }
        elseif ((Test-Under $full $cwd) -and -not (Test-Path -LiteralPath $full)) {
          # A new file: no copy needed, but log it so the next chat can tell a note is missing (D27 fix 4).
          Write-Log ("new file: " + $full.Substring($cwd.TrimEnd('\').Length).TrimStart('\'))
        }
      }
    }
  }
  elseif ($tool -eq 'Bash' -or $tool -eq 'PowerShell' -or $isShellTool) {
    $cmd = [string]$ti.command
    if ($isShellTool -and $ti.cwd) { $tw = Get-Full ([string]$ti.cwd) $work; if ($tw) { $work = $tw } }   # the app's terminal can start elsewhere
    # Fill in $env:X, ${env:X}, %X% and $HOME, so "$env:USERPROFILE\Desktop" is seen for what it is.
    $cmdX = [regex]::Replace($cmd, '(?i)\$\{?env:([a-z_][a-z0-9_]*)\}?|%([a-z_][a-z0-9_]*)%|\$HOME\b|\$\{HOME\}', {
      param($m)
      $n = if ($m.Groups[1].Success) { $m.Groups[1].Value } elseif ($m.Groups[2].Success) { $m.Groups[2].Value } else { 'USERPROFILE' }
      $v = [Environment]::GetEnvironmentVariable($n); if ($v) { $v } else { $m.Value }
    })
    # Fill in simple names the command sets itself ($p = "C:\..."; Remove-Item "$p\x.txt"), so the files it names are
    # seen, copied and shown (audit 12-21). A name set twice, or from a calculation, is left alone.
    $vars = @{}; $twice = @{}
    foreach ($m in [regex]::Matches($cmdX, '(?:^|[;{\n&|])\s*(?:\$([A-Za-z_]\w*)\s*=\s*|([A-Za-z_]\w*)=)(?:"([^"\r\n]*)"|''([^''\r\n]*)''|([^\s;&|"''$(@]+)(?=\s*(?:[;&|\r\n]|$)))')) {
      $vn = $m.Groups[1].Value + $m.Groups[2].Value
      $vv = $m.Groups[3].Value + $m.Groups[4].Value + $m.Groups[5].Value
      if ($m.Groups[3].Success) { foreach ($k in @($vars.Keys)) { $vv = [regex]::Replace($vv, '(?i)\$\{?' + $k + '\b\}?', $vars[$k].Replace('$', '$$')) } }
      if ($vars.ContainsKey($vn) -and $vars[$vn] -ne $vv) { $twice[$vn] = 1 }
      if (-not $vv -or $vv.Contains('$')) { $twice[$vn] = 1 }
      $vars[$vn] = $vv
    }
    foreach ($k in @($twice.Keys)) { $vars.Remove($k) }
    if ($vars.Count) {
      $cmdX = [regex]::Replace($cmdX, '"[^"]*"|''[^'']*''|\$\{?([A-Za-z_]\w*)\}?(?!\w)(?!\s*=(?!=))([\\/][^\s;|&)"'']*)?', {
        param($m)
        if ($m.Value.StartsWith('"')) {
          return [regex]::Replace($m.Value, '\$\{?([A-Za-z_]\w*)\}?', { param($v) if ($vars.ContainsKey($v.Groups[1].Value)) { $vars[$v.Groups[1].Value] } else { $v.Value } })
        }
        if ($m.Groups[1].Success -and $vars.ContainsKey($m.Groups[1].Value)) { return '"' + $vars[$m.Groups[1].Value] + $m.Groups[2].Value + '"' }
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
      $dep = 0; $e1 = $live.Length; for ($n1 = $k + 1; $n1 -lt $live.Length; $n1++) { if ($live[$n1] -eq '(') { $dep++ } elseif ($live[$n1] -eq ')') { if (--$dep -eq 0) { $e1 = $n1; break } } }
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
    $at0 = '(?im)(?:^|[;&|(\n{]|\s-exec(?:dir)?\s|\bcmd(?:\.exe)?\s+//?[ck]|\bxargs(?:\s+-\S+)*|\b(?:then|do|else)\s)\s*["'']?(?:(?:sudo|command|nohup|env|time|npx|bunx|(?:pnpm|yarn)\s+dlx)(?:\s+(?:-y|--yes))?\s+)*\\?(?:/(?:usr/)?bin/)?'
    $delShort = $at0 + '(rm|del|rmdir|rd|erase|ri|unlink|rimraf|shred|trash)(?=[\s;|&)"'']|$)'
    $git = '\bgit(?:\.exe)?\b[^;|&\n]*?\s'
    $delLong = '(?i)(\bRemove-Item\b|\bClear-Content\b|\bClear-RecycleBin\b|\bClear-Disk\b|\bFormat-Volume\b|\bRemove-Partition\b|' + $git + '(clean|rm|branch\s+[^;|&\n]*-D)(?=\s|$)|' +
      '\[(System\.)?IO\.(File|Directory)\]::Delete|\.Delete\(|FileSystem\]::Delete(File|Directory)|\bshutil\.rmtree\b|\bos\.(remove|unlink|rmdir|removedirs)\b|\.(unlink|rmdir)\(|\bsend2trash\b|' +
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
      foreach ($bd in $bases) { $f = Get-Full $tk $bd; if ($f -and (Test-Path -LiteralPath $f)) { return $f } }
      return $null
    }
    # Files a command reaches without naming them (review 12-24: a name changed "in every chapter" was neither asked about nor
    # copied): wildcards (Drafts/*.txt), names it works out as it goes (ch$i.txt), and every file in a folder it goes through.
    $keepMax = 200; $keepMaxBytes = 200MB
    $script:walked = 0; $script:walkFull = $false; $walkClock = [Diagnostics.Stopwatch]::StartNew()
    $skipDirs = @('.git', 'node_modules', '.venv', '__pycache__')
    function Find-Files([string]$root, [string]$leaf, [bool]$deep) {
      $got = New-Object System.Collections.Generic.List[string]
      if (-not $root -or -not (Test-Under $root $cwd) -or -not [IO.Directory]::Exists($root)) { return ,$got }
      $leaf = $leaf.Replace('[', '`['); $todo = New-Object System.Collections.Generic.Stack[string]; $todo.Push($root)
      while ($todo.Count) {
        if ($script:walked -gt 20000 -or $walkClock.ElapsedMilliseconds -gt 4000) { $script:walkFull = $true; break }
        $d = $todo.Pop()
        try { foreach ($f in [IO.Directory]::EnumerateFiles($d)) { $script:walked++; if ([IO.Path]::GetFileName($f) -like $leaf) { $got.Add($f) } } } catch {}
        if ($deep) { try { foreach ($sd in [IO.Directory]::EnumerateDirectories($d)) { if ($skipDirs -notcontains [IO.Path]::GetFileName($sd) -and $sd -ine "$base\copies" -and $sd -ine "$base\saved_chats") { $todo.Push($sd) } } } catch {} }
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
    $deepRx = '(?i)-Recurse\b|\bfind\b|\brglob\b|\bwalk\b|\*\*|AllDirectories|\brecursive\b'
    # "git checkout notes.md" throws changes away too; "git checkout draft-two" (a branch) doesn't.
    if (-not $isUndo -and $code -match ('(?i)' + $git + 'checkout\s')) {
      foreach ($m in [regex]::Matches($cmdX, '(?i)' + $git + 'checkout\s+([^;|&\n]+)')) {
        if ($m.Groups[1].Value -match '(^|\s)(-b|-B|--orphan|-t|--track)(\s|$)') { continue }
        foreach ($x in [regex]::Matches($m.Groups[1].Value, '"([^"]*)"|''([^'']*)''|(\S+)')) { $x1 = $x.Groups[1].Value + $x.Groups[2].Value + $x.Groups[3].Value; if ($x1 -notmatch '^-' -and (Find-Named $x1)) { $isUndo = $true } }
      }
    }
    if ($isDelete) {
      # What it deletes: the words in the parts of the command that do the deleting.
      foreach ($seg in ($cmdX -split '[;\r\n]|&&|\|\|')) {
        if (-not ($seg -match $delShort -or $seg -match $delLong)) { continue }
        if ($seg -match '(?i)\|\s*(%|foreach|ri\b|rm\b|del\b|Remove-Item)|\bxargs\b|\bfind\b|\bgit\b|::Delete|rmtree|\bos\.|\.unlink') { $delUnknown = $true }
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
          $f = Find-Named $x
          if (-not $f) {
            $hit = @(); if ($x -match '[*?]') { $hit = Expand-Words @($x) ($seg -match $deepRx) $false }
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
      $reasons.Add($(if (-not $what) { "This deletes something, and I can't tell exactly what." } elseif ($delUnknown) { "This deletes $what, and maybe more." } else { "This deletes $what." }))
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
      $reasons.Add($(if ($undoFiles.Count) { "This throws away the latest changes to $(Join-Names $undoFiles)." } else { "This throws away recent changes, and I can't tell exactly which." }))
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
    $inPlace = '\bsed\b[^|;\n]*?\s(-[a-zA-Z]*i|--in-place)|\b(perl|ruby)\b[^|;\n]*?\s-\w*i|\binplace\b|\btruncate\b[^|;\n]*\s(-s|--size)|\btee\b|\bTee-Object\b|\bExpand-Archive\b|\bunzip\b|\bExtractTo(Directory|File)\b|\btar\b[^|;\n]*\s-?\w*x|\b7z\w*(\.exe)?\s+[xe]\b|\bunrar\b|\bshutil\.(copy|move)|\bos\.(rename|replace)\(|\bwriteFile(Sync)?\(|\b(rename|copyFile)(Sync)?\('
    $script:shellWrites = $cmdX -match '(?i)(\bSet-Content\b|\bAdd-Content\b|\bOut-File\b|\bMove-Item\b|\bRename-Item\b|\bCopy-Item\b|\bNew-Item\b|\bmv\b|\bcp\b|\bsed\s+-i|(?<![\d-])>(?!&)|::(Write|Append|Copy|Move|Delete|Replace)|\bRemove-Item\b|\bClear-Content\b)' -or $shellText -match $copyRx
    # 5 Outside the folder: quoted paths first (they may hold spaces), then unquoted ones.
    $cands = New-Object System.Collections.Generic.List[string]
    foreach ($q in $quoted) { if ($q -match '^\s*([a-zA-Z]:[\\/]|\\\\[\w.$-]{2,}\\[\w$]|//[\w.$-]{2,}/[\w$]|/[a-zA-Z]/|~[\\/]|\.\.([\\/]|$))') { $cands.Add($q) } }
    foreach ($m in [regex]::Matches($bare, '(?i)(?<![\w.])([a-z]:[\\/][^\s|;,)"]*|(?<!\\)\\\\[\w.$-]{2,}\\[\w$][^\s|;,)"]*|(?<![:/])//[\w.$-]{2,}/[\w$][^\s|;,)"]*|/[a-z]/[^\s|;,)"]*|~[\\/][^\s|;,)"]*|\.\.(?=[\\/\s;|)]|$)[^\s|;,)"]*)')) { $cands.Add($m.Value) }
    # And inside "$( )": OUT="$(mv notes.txt /c/Users/Public/)" goes there just the same.
    foreach ($a in $subs) { foreach ($m in [regex]::Matches($a, '(?i)(?<![\w.])([a-z]:[\\/][^\s|;,)"'']*|(?<![\\\w:/])(?:\\\\|//)[\w.$-]{2,}[\\/][\w$][^\s|;,)"'']*|/[a-z]/[^\s|;,)"'']*|~[\\/][^\s|;,)"'']*)')) { $cands.Add($m.Value) } }
    $progDirs = @($env:ProgramFiles, ${env:ProgramFiles(x86)}, $env:windir, $(if ($env:LOCALAPPDATA) { Join-Path $env:LOCALAPPDATA 'Programs' })) | Where-Object { $_ }
    foreach ($c in $cands) {
      if ($c -match '^/[a-zA-Z]/[a-zA-Z]{0,3}$' -and $code -match '(?i)\b(sed|awk|grep|perl)\b') { continue }   # sed's /a/p is a pattern, not drive A
      $full = Get-Full $c $work
      if ($full -match '^[a-zA-Z]:\\' -and -not [IO.Directory]::Exists($full.Substring(0, 3))) { continue }   # no such drive
      # Running an installed program is not working outside the project; what it is given still counts.
      if (@($progDirs | Where-Object { Test-Under $full $_ }).Count -and $cmdX -match ('(?im)(?:^|[;&|({=])\s*(?:[&.]\s*)?["'']?' + [regex]::Escape($c))) { continue }
      # Reading a file the owner named, or copying it in: no box. Moving, deleting, writing to it or taking it anywhere else still asks.
      if ((Test-Outside $full -Shell) -and (Test-NamedByOwner $full) -and (Test-OnlyLooks $cmdX)) { continue }
      if (Test-Outside $full -Shell) { $reasons.Add("This $(if ($script:shellWrites) { 'may change' } else { 'uses' }) something outside your project folder: $full."); break }
    }
    # The chat itself moved out of the project: plain file names now mean files out there.
    if ($script:shellWrites -and (Test-Outside $work)) { $reasons.Add("This works outside your project folder, in $work.") }
    # 6, 7 and the copy: files the command names, when it writes, moves or deletes.
    $writeRx = '(?i)(\bSet-Content\b|\bAdd-Content\b|\bOut-File\b|\bMove-Item\b|\bRename-Item\b|\bCopy-Item\b|\bNew-Item\b|\bmv\b|\bcp\b|\bsed\s+-i|(?<![\d-])>|::(Write|Append|Copy|Move|Delete|Replace)|\bopen\([^)]*[''"][wa]|\.write_(text|bytes)\(|\bRemove-Item\b|\bClear-Content\b|' + $inPlace + ')'
    # A script of the project that the command runs: read it too, only to know which files need a copy first.
    $scriptText = ''; $scriptDirs = New-Object System.Collections.Generic.List[string]
    if ($code -match '(?i)\b(python[\d.]*|py|node|bash|sh|powershell|pwsh|perl|ruby|deno|bun)(\.exe)?\b|(?m)(?:^|[;&|])\s*(?:[&.]\s*)?\.?[\\/]') {
      foreach ($m in [regex]::Matches($cmdX, '(?i)"([^"]+\.(?:py|ps1|sh|js|mjs|cjs|rb|pl|bat|cmd))"|''([^'']+\.(?:py|ps1|sh|js|mjs|cjs|rb|pl|bat|cmd))''|([^\s;|&()"'']+\.(?:py|ps1|sh|js|mjs|cjs|rb|pl|bat|cmd))(?=[\s;|&)]|$)')) {
        $f = Find-Named ($m.Groups[1].Value + $m.Groups[2].Value + $m.Groups[3].Value)
        if ($f -and (Test-Under $f $cwd) -and -not (Test-Under $f (Join-Path $base 'tools')) -and [IO.File]::Exists($f) -and (Get-Item -LiteralPath $f).Length -lt 300KB) { $scriptText += "`n" + [IO.File]::ReadAllText($f); $scriptDirs.Add((Split-Path $f)) }
      }
    }
    $writes = $cmdX -match $writeRx -or $shellText -match $copyRx
    if ($writes -or $isDelete -or $isUndo -or ($scriptText -and $scriptText -match $writeRx)) {
      $onlyAppends = ($cmdX -match '(?i)(\bAdd-Content\b|>>|::AppendAll|Out-File[^|;]*-Append)') -and
                     ($cmdX -notmatch '(?i)(\bSet-Content\b|::WriteAll|\bRemove-Item\b|\bMove-Item\b|\bRename-Item\b|\bClear-Content\b|(?<![>\d-])>(?![>&]))') -and
                     ($cmdX -notmatch '(?i)\breplac(es|ing)\b|\bsupersed|\breopen|\boverrid')   # an added entry that replaces one is a change
      $tokens = New-Object System.Collections.Generic.List[string]
      foreach ($q in $quoted) { $tokens.Add($q) }
      foreach ($w in ($bare -split '[\s;|&(){}=,]+')) { if ($w -and $w -notmatch '^[-$@]' -and $w -ne '""') { $tokens.Add($w) } }
      # Files it names ($direct), then files it reaches ($reach).
      $direct = New-Object System.Collections.Generic.List[string]; $reach = New-Object System.Collections.Generic.List[string]
      $seen = @{}; $n = 0
      foreach ($tk in $tokens) {
        if (++$n -gt 1000) { break }
        if ($tk.Length -gt 400 -or $tk -match '[*?<>]') { continue }   # also "." and short folder names: files copied there replace ones with the same name (audit 12-28)
        $full = Find-Named $tk
        if (-not $full -or $seen.ContainsKey($full)) { continue }
        $seen[$full] = 1; $direct.Add($full)
      }
      foreach ($f in $delFiles) { if (-not $seen.ContainsKey($f)) { $seen[$f] = 1; $direct.Add($f) } }

      # Changes many files: it goes through them one by one, or edits or moves whatever a wildcard matches. A command that only
      # reads many files and writes its answer to one fixed file (cat *.txt > all.txt) is not that.
      $inner = { param($t) @([regex]::Matches($t, '"([^"\r\n]*)"|''([^''\r\n]*)''') | ForEach-Object { $_.Groups[1].Value + $_.Groups[2].Value }) + @([regex]::Replace($t, '"[^"\r\n]*"|''[^''\r\n]*''', ' ') -split '[\s;|&()=,]+' | Where-Object { $_ -and $_ -notmatch '^-' }) }
      $perItem = '(?im)\bForEach(-Object)?\b|\|\s*%|\.ForEach\(|\bfor\s+[\w,\s()]+\sin\b|\bfor\s*\(|\bwhile\b|\s-exec(dir)?\s|\bxargs\b|\.map\('
      $spread = '(?i)\b(Move|Rename|Copy)-Item\b|\b(mv|cp|ren|rename|copy|move|xcopy|robocopy)\s|\b(Set|Clear|Add)-Content\b[^|;\n]*[*?]|\bsed\b[^|;\n]*?\s(-[a-zA-Z]*i|--in-place)|\b(perl|ruby)\b[^|;\n]*?\s-\w*i|\binplace\b|\btruncate\b'
      $fixedOut = '(?i)(?<![\d-])>>?\s*("[^"$*{]*"|''[^'']*''|[^\s;|&)$"''*{(]+)|\b(Out-File|Set-Content|Add-Content|tee|Tee-Object)\s+(-\w+\s+)*("[^"$*{]*"|''[^'']*''|(?!-)[^\s;|&)}$"''*{(]+)(?=[\s;|&)}]|$)|\bopen\(\s*[''"][^''"{}$%]*[''"]\s*,\s*[''"][wa]|\bPath\(\s*[''"][^''"{}]*[''"]\s*\)\.write_(text|bytes)\('
      $goRx = '(?i)\b(Get-ChildItem|gci|dir|ls|find|glob|rglob|iglob|iterdir|walk|listdir|scandir|readdir(Sync)?|globSync|GetFiles|EnumerateFiles)\b'
      foreach ($part in @(@($code, $cmdX, $true), @($scriptText, $scriptText, $false))) {
        $pc = $part[0]; if (-not $pc) { continue }
        if ($pc -notmatch $perItem -and $pc -notmatch $spread) { continue }
        if ([regex]::Replace($part[1], $fixedOut, ' ') -notmatch $writeRx) { continue }
        foreach ($sd in $scriptDirs) { if (-not $part[2] -and -not $bases.Contains($sd)) { $bases.Add($sd) } }
        $ws = @(& $inner $part[1]) + @(if ($part[2]) { & $inner $pc })
        foreach ($f in (Expand-Words $ws ($pc -match $deepRx) (($pc -match $goRx) -and ($pc -match $perItem)))) { if ($f -and -not $seen.ContainsKey($f)) { $seen[$f] = 1; $reach.Add($f) } }
      }
      # Copied or moved into a folder: the files with the same names already there get replaced.
      if ("$code`n$scriptText" -match '(?i)\b(Copy-Item|Move-Item)\b|\b(cp|mv|copy|move|xcopy|robocopy|cpi|mi|install)\s|\bshutil\.(copy|move)') {
        $into = @($direct | Where-Object { (Test-Under $_ $cwd) -and [IO.Directory]::Exists($_) })
        # No place given (Copy-Item "X"), or "here" said another way: the folder it works in.
        if ("$cmdX`n$scriptText" -match '(?i)\$\{?PWD\b|\bpwd\b|Get-Location|getcwd|\bcwd\b|["'']\.[\\/]?["'']' -or $cmdX -match '(?im)(?:^|[;&|(\n{])\s*(Copy-Item|Move-Item|cpi|mi|copy|move)\s+(-(Literal)?Path\s+|-Force\s+)*("[^"]*"|''[^'']*''|[^\s;|&"''-][^\s;|&"'']*)(\s+-(Force|Verbose|PassThru|Recurse|Confirm:\$false)|\s+-ErrorAction\s+\w+)*\s*(?=[;|&)}\r\n]|$)') {
          foreach ($d in @($bases) + @($scriptDirs)) { if ((Test-Under $d $cwd) -and $into -notcontains $d) { $into += $d } }
        }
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
      # Unpacking: the files in the zip that are already in the project.
      if ($code -match '(?i)\bExpand-Archive\b|\bunzip\b|\bExtractTo(Directory|File)\b') {
        foreach ($zf in @($direct | Where-Object { $_ -match '(?i)\.zip$' -and [IO.File]::Exists($_) })) {
          try {
            Add-Type -AssemblyName System.IO.Compression.FileSystem; $za = [IO.Compression.ZipFile]::OpenRead($zf)
            try {
              $to = @($direct | Where-Object { [IO.Directory]::Exists($_) }) + @($bases)
              foreach ($e in @($za.Entries | Select-Object -First 5000)) { foreach ($d in $to) { $t = Get-Full $e.FullName $d; if ($t -and $e.Name -and (Test-Under $t $cwd) -and -not $seen.ContainsKey($t) -and [IO.File]::Exists($t)) { $seen[$t] = 1; $reach.Add($t) } } }
            } finally { $za.Dispose() }
          } catch { $reasons.Add('This unpacks a file here and may replace files with the same names.') }
        }
      }
      if ($code -match '(?i)\btar\b[^|;\n]*\s-?\w*x|\b7z\w*(\.exe)?\s+[xe]\b|\bunrar\b') { $reasons.Add('This unpacks a file here and may replace files with the same names.') }

      $inBase = $base.TrimEnd('\') + '\'; $inSet = Join-Path $cwd '.claude'
      foreach ($full in @(@($direct) + @($reach))) {
        # Thousands of files: only those that can be an original or one of our pages get the slower look.
        if (-not $originals.Count -and -not $full.StartsWith($inBase, [StringComparison]::OrdinalIgnoreCase) -and -not $full.StartsWith($inSet, [StringComparison]::OrdinalIgnoreCase)) { continue }
        if (Test-Original $full) { $changes = $true; $reasons.Add("This may change one of your originals: $(Get-Short $full).") }
        if ((Test-Guarded $full) -and -not $onlyAppends) { $changes = $true; $reasons.Add("This may change $(Get-Guarded $full).") }
      }
      # Room for the copies: what it names first. Too many or too big: no half set of copies, it asks instead.
      $bytes = 0
      foreach ($full in $direct) { if ([IO.File]::Exists($full) -and (Test-Keepable $full) -and $toCopy.Count -lt $keepMax -and -not $toCopy.Contains($full)) { $toCopy.Add($full) } }
      $many = New-Object System.Collections.Generic.List[string]
      foreach ($f in $reach) {
        if (-not [IO.File]::Exists($f)) { continue }
        if ($f.StartsWith($inBase, [StringComparison]::OrdinalIgnoreCase) -and -not (Test-Keepable $f)) { continue }
        $many.Add($f); $bytes += (New-Object IO.FileInfo $f).Length
      }
      if ($many.Count -gt $keepMax -or $bytes -gt $keepMaxBytes -or $script:walkFull) {
        Write-Log "no copies (too many: $($many.Count) files, $([int]($bytes / 1MB)) MB$(if ($script:walkFull) { ', and more' })): $($cmd.Substring(0, [Math]::Min(120, $cmd.Length)) -replace '\s+', ' ')"
        $reasons.Add("This may change $(if ($script:walkFull) { 'a great many' } else { $many.Count }) files at once. That's too much to keep copies of first, so I couldn't put them back.")
      } else { foreach ($f in $many) { if (-not $toCopy.Contains($f)) { $toCopy.Add($f) } } }
      # Originals named only by file name (the command may run from a subfolder).
      foreach ($o in $originals) {
        if ($o -and $cmdX.IndexOf([IO.Path]::GetFileName($o), [StringComparison]::OrdinalIgnoreCase) -ge 0 -and -not ($reasons -like '*one of your originals*')) { $changes = $true; $reasons.Add("This may change one of your originals: $(Get-Short $o)."); break }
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
  # The box is read by the owner: plain words, the file's name, and the truth about whether it can be put back.
  $undo = ''
  if ($isDelete) {
    $missing = @($delFiles | Where-Object { -not $kept.Contains($_) }).Count
    $keptDel = @($delFiles | Where-Object { $kept.Contains($_) })
    if ($keptDel.Count -and -not $missing -and -not $delDirs.Count -and -not $delUnknown) { $undo = $(if ($keptDel.Count -eq 1) { ' A copy is kept, so you can put it back.' } else { ' Copies are kept, so you can put them back.' }) }
    elseif ($keptDel.Count) { $undo = " Copies are kept only of $(Join-Names $keptDel)." }
    else { $undo = ' No copy is kept, so I can''t put it back.' }
  } elseif ($isUndo) {
    $undo = $(if ($undoFiles.Count -and -not @($undoFiles | Where-Object { -not $kept.Contains($_) }).Count) { ' A copy of how it is now is kept.' } else { ' No copy of how it is now is kept, so I can''t put it back.' })
  } elseif ($changes -and $kept.Count) { $undo = ' A copy of the old version is kept.' }
  Send-Verdict ('BotBoard: ' + (($reasons | Select-Object -Unique) -join ' ') + $undo + ' OK?')
}
catch {
  if (-not $inBoard) { exit 0 }   # not a Bot Board project (or unreadable input): stay out of the way
  $msg = $_.Exception.Message
  try {
    $out = @{ hookSpecificOutput = @{ hookEventName = 'PreToolUse'; permissionDecision = 'ask'; permissionDecisionReason = "BotBoard: my safety check hit a problem ($msg), so I'm asking instead. OK to go on?" } }
    [Console]::Out.Write((ConvertTo-PlainJson $out))
  } catch {}
  Write-Log "guard error (asked): $msg"
  exit 0
}
