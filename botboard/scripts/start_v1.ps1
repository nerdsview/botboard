# NerdsView start-of-chat step, version 1 (chunk 1).
# If the project has a Bot Board, hand the start page to the AI. Otherwise, point to setup.
# PowerShell only; no Python or Node. Never fails the chat: any error -> exit 0 with nothing.
param([string]$Project)   # by hand (setup check 6): -Project <folder>, so it never waits on input (live test 12-20)
$ErrorActionPreference = 'SilentlyContinue'
try {
  $raw = if ($Project) { (@{ cwd = $Project } | ConvertTo-Json -Compress) } else { (New-Object IO.StreamReader([Console]::OpenStandardInput(), (New-Object Text.UTF8Encoding $false))).ReadToEnd() }
  $in = $null
  try { $in = $raw | ConvertFrom-Json } catch {}
  . (Join-Path $PSScriptRoot 'nv_common.ps1')
  $opened = if ($in -and $in.cwd) { [string]$in.cwd } else { (Get-Location).Path }
  if ($Project) { $env:CLAUDE_PROJECT_DIR = $null }   # by hand: the folder that was asked for, nothing else
  $cwd = Find-NvProject $opened   # the project folder, also when the chat was opened in one of its subfolders
  if (-not $cwd) { $cwd = $opened }
  $src = if ($in -and $in.source) { [string]$in.source } else { 'startup' }
  $page = Join-Path $cwd 'BotBoard\START_PAGE.md'
  if (Test-Path -LiteralPath $page) {
    $text = [System.IO.File]::ReadAllText($page, [System.Text.Encoding]::UTF8)
    # Claude cuts an add-on's start note over 10,000 characters down to its first 2 KB (audit 12-21: a chat lost its
    # rules and the owner's preferences that way). So the note is built from parts, most important first, and the long
    # ones are shortened, with a pointer to the rest, to stay under 9,000 bytes.
    # Saved chats and file copies can hold anything a chat has read, passwords too: Git leaves them out (review 12-24).
    try {
      $gi = Join-Path $cwd 'BotBoard\.gitignore'
      if (-not (Test-Path -LiteralPath $gi)) { [IO.File]::WriteAllText($gi, "# Made by BotBoard. Saved chats and copies can hold private things, so Git leaves them out.`nsaved_chats/`ncopies/`nreviews/`nguard_log.txt`nINDEX.md`n", (New-Object Text.UTF8Encoding $false)) }
    } catch {}
    $limit = 9000
    $parts = New-Object System.Collections.Generic.List[object]
    function Add-Part([int]$order, [string]$body, [string]$more = '', [int]$cap = 0) { if ($body) { $parts.Add([pscustomobject]@{ O = $order; T = $body.Trim(); More = $more; Cap = $cap }) } }
    Add-Part 10 "BotBoard found at $cwd\BotBoard. Its start page and the owner's rules are below. Follow them in every reply."
    Add-Part 40 ("## The start page (BotBoard\START_PAGE.md)`n`n" + $text) $page 5600
    # The owner's rules: the Always list in PLAN.md. Every chat gets them (audit 12-21: "make that a rule" didn't reach the next chat).
    $rules = Get-RuleList (Join-Path $cwd 'BotBoard\PLAN.md')
    if ($rules.Count) { Add-Part 30 ("## The owner's rules (the Always list in BotBoard\PLAN.md)`n`nThey apply to everything you do here, small jobs too. Check what you made against them before you say it's done.`n`n" + ($rules -join "`n")) (Join-Path $cwd 'BotBoard\PLAN.md') 2200 }
    $msg = 'BotBoard: loaded.'
    # Weekly backup: report the last result; start one in the background if due (never slows the chat).
    $bs = Join-Path $cwd 'BotBoard\backup_status.json'
    $due = $true; $bline = 'Backup: none yet.'
    if (Test-Path -LiteralPath $bs) {
      try {
        $b = Get-Content -LiteralPath $bs -Raw -Encoding UTF8 | ConvertFrom-Json
        $age = ((Get-Date) - [datetime]$b.when).TotalDays
        # A failed one is tried again once a day, not at every chat (audit 12-21: a full drive would be filled again and again).
        $due = if ($b.ok) { $age -ge 7 } else { $age -ge 0.8 }
        $bline = if ($b.ok) { "Backup: $($b.message) ($([int]$age) days ago)." } else { "Backup: $($b.message). Say this first, in one line, and offer to fix it (BotBoard\nerdsview_settings.json: backup_folder = another place, backup_keep = how many to keep; then run backup_v1.ps1 -Project `"$cwd`" -Force from $PSScriptRoot)." }
      } catch {}
    }
    if ($due) {
      $bk = Join-Path $PSScriptRoot 'backup_v1.ps1'
      Start-Process -FilePath 'powershell' -WindowStyle Hidden -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$bk`"", '-Project', "`"$cwd`"")
      $bline += ' A new backup is running in the background.'
    }
    Add-Part 50 $bline

    # Chunk 3 (D32): the first line. Project, last step, next step, backup; plus follow-ups due.
    try {
      $bb = Join-Path $cwd 'BotBoard'
      # Cut long text at a word break, not mid-word (walkthrough 12-20).
      $cut = { param($s, $n) $s = ($s -replace '\*\*', '' -replace '`', '').Trim().TrimEnd('.'); if ($s.Length -gt $n) { $t = $s.Substring(0, $n - 3); $sp = $t.LastIndexOf(' '); if ($sp -gt $n / 2) { $t = $t.Substring(0, $sp) }; $t.TrimEnd(' ', ',', ';', ':', '.') + '...' } else { $s } }
      $lastS = ''; $nextS = ''
      $cuf = Join-Path $bb 'CATCH_UP.md'
      if (Test-Path -LiteralPath $cuf) {
        $inNote = $false
        foreach ($l in [IO.File]::ReadAllLines($cuf, [Text.Encoding]::UTF8)) {
          if ($l -match '^## (?!\{)') { if ($inNote) { break }; $inNote = $true; continue }
          if ($l -match '^## \{') { if ($inNote) { break }; continue }
          if ($inNote -and $l -match '^\s*-\s*\*\*Done:\*\*\s*(.+)$') { $lastS = & $cut $Matches[1] 90 }
          if ($inNote -and $l -match '^\s*-\s*\*\*Open:\*\*\s*(.+)$') { $nextS = & $cut $Matches[1] 90 }
        }
      }
      # The plan's next unticked part beats the note's "Open".
      $pf = Join-Path $bb 'PLAN.md'
      if (Test-Path -LiteralPath $pf) {
        $pl = [IO.File]::ReadAllLines($pf, [Text.Encoding]::UTF8); $ja = -1
        for ($i = 0; $i -lt $pl.Length; $i++) { if ($pl[$i] -match '^### Job: ') { $ja = $i } }
        if ($ja -ge 0) { for ($i = $ja + 1; $i -lt $pl.Length; $i++) { if ($pl[$i] -match '^#{2,3} ') { break }; if ($pl[$i] -match '^\s*[-*]\s*\[ \]\s*(.+)$') { $nextS = & $cut $Matches[1] 90; break } } }
      }
      $bshort = if ($bline -match '^Backup: none yet') { 'none yet' } elseif ($bline -match 'Say this first') { 'FAILED' } else { 'fine' }
      $dot = { param($x) if ($x.EndsWith('...')) { $x } else { "$x." } }   # no "lists...." (bench 12-20)
      $first = "**$(Split-Path $cwd -Leaf).** Last: $(& $dot $(if ($lastS) { $lastS } else { 'nothing yet' })) Next: $(& $dot $(if ($nextS) { $nextS } else { 'not set' })) Backup: $bshort."
      $due = New-Object System.Collections.Generic.List[string]
      $ff = Join-Path $bb 'FOLLOW_UPS.md'
      if (Test-Path -LiteralPath $ff) {
        $today = (Get-Date).Date
        foreach ($l in [IO.File]::ReadAllLines($ff, [Text.Encoding]::UTF8)) {
          if ($l -match '^\|\s*(\d{4}-\d{2}-\d{2})\s*\|\s*([^|]+?)\s*\|\s*([^|]*?)\s*\|\s*([^|]*?)\s*\|') {
            $dd = [datetime]::ParseExact($Matches[1], 'yyyy-MM-dd', $null)
            if ($dd -le $today -and $Matches[4] -notmatch '(?i)done|dropped') { $due.Add("$($Matches[2])$(if ($dd -lt $today) { " (due $($Matches[1]))" })") }
          }
        }
      }
      if ($due.Count) { $first += " Due: " + (($due | Select-Object -First 3) -join '; ') + $(if ($due.Count -gt 3) { " (+$($due.Count - 3) more)" } else { '' }) + '.' }
      # Chunk 11: the monthly check. First visit sets the clock; at 30+ days it runs in the background.
      $tsf = Join-Path $bb 'tidy_status.json'
      if (-not (Test-Path -LiteralPath $tsf)) {
        [IO.File]::WriteAllText($tsf, ([ordered]@{ when = (Get-Date).ToString('s'); ok = $true; flags = 0; message = 'first check in 30 days' } | ConvertTo-Json), (New-Object Text.UTF8Encoding $false))
      } else {
        $ts = Get-Content -LiteralPath $tsf -Raw -Encoding UTF8 | ConvertFrom-Json
        $tage = ((Get-Date) - [datetime]$ts.when).TotalDays
        if (-not $ts.ok) { $first += " Monthly check FAILED ($($ts.message))." }
        elseif ($ts.flags -gt 0 -and $tage -lt 7) { $first += " Monthly check: $($ts.flags) thing(s) to look at." ; Add-Part 90 "Monthly check report: BotBoard\TIDY_REPORT.md. Offer once to walk through it (the Admin helper's job if there is one); retire only with the owner's yes, using the retire step: powershell -NoProfile -ExecutionPolicy Bypass -File `"$(Join-Path $PSScriptRoot 'retire_v1.ps1')`" -Project `"$cwd`" -Path `"<file>`" -Why `"<their reason>`" (or -OldNotes 10 for catch-up notes). Run the check again any time: tidy_v1.ps1 -Project in the same folder." }
        if ($tage -ge 30 -and ($src -eq 'startup' -or $src -eq 'clear')) {
          Start-Process -FilePath 'powershell' -WindowStyle Hidden -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$(Join-Path $PSScriptRoot 'tidy_v1.ps1')`"", '-Project', "`"$cwd`"")
        }
      }
      Add-Part 20 "First line of your first reply (start-page rule 1), as is unless you know it's wrong:`n$first"
      if ($src -eq 'startup' -or $src -eq 'clear') {
        $flf = Get-FirstLineFile ([string]$in.session_id)
        if ($flf) { [IO.File]::WriteAllText($flf, $first, (New-Object Text.UTF8Encoding $false)) }
      }
    } catch {}

    # D37: a chat that was just condensed is often a broad one.
    if ($src -eq 'compact') { Add-Part 25 "This chat was just condensed. If it now spans more than one big topic, suggest a dedicated chat for one of them (once; start-page rule)." }

    # D36: plain facts the first line may show, so the owner sees what the Bot Board holds.
    try {
      $bbd = Join-Path $cwd 'BotBoard'
      $nChats = @(Get-ChildItem -LiteralPath (Join-Path $bbd 'saved_chats') -Filter *.md -ErrorAction SilentlyContinue | Where-Object { $_.Name -ne 'INDEX.md' }).Count
      $nDec = @(Select-String -LiteralPath (Join-Path $bbd 'DECISIONS.md') -Pattern '^## (?!\{)' -ErrorAction SilentlyContinue).Count
      $nOut = @(Select-String -LiteralPath (Join-Path $bbd 'RULED_OUT.md') -Pattern '^\| \d{4}-' -ErrorAction SilentlyContinue).Count
      $les = @(Get-LessonList (Join-Path $bbd 'LESSONS.md')); $nLes = $les.Count
      Add-Part 80 "Bot Board facts: $nChats chats saved, $nDec decisions, $nOut ideas ruled out, $nLes lessons."
      if ($nLes) { Add-Part 70 ("## Lessons from the owner (newest first; details in BotBoard\LESSONS.md). Follow the ones that fit the job.`n`n" + ((@($les)[($nLes - 1)..0] | Select-Object -First 12) -join "`n")) (Join-Path $bbd 'LESSONS.md') 1000 }
    } catch {}

    # Chunk 13: which helpers this project has.
    $hn = @(Get-ChildItem -LiteralPath (Join-Path $cwd 'BotBoard\Helpers') -Filter *.md -ErrorAction SilentlyContinue | Where-Object { $_.Name -notmatch '^(_|README)' } | ForEach-Object BaseName)
    if ($hn.Count) { Add-Part 85 "Helpers here (say 'Be the <Name>'): $($hn -join ', ')." }

    # About you (D27 fix 2): shared by all the owner's projects, in Documents\BotBoard.
    $about = Join-Path $(if ($env:NERDSVIEW_HOME) { $env:NERDSVIEW_HOME } else { Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'BotBoard' }) 'About you.md'
    if (Test-Path -LiteralPath $about) {
      $at = [System.IO.File]::ReadAllText($about, [System.Text.Encoding]::UTF8)
      $aw = ($at -split '\s+' | Where-Object { $_ }).Count
      Add-Part 60 ("## About the owner (all projects; $about)`n`n" + $at) $about 99999
      if ($aw -gt 400) { Add-Part 61 "(About you.md is $aw words, over its 400-word cap. Offer once to merge or trim it.)" }
    } else {
      Add-Part 60 "No About you.md yet ($about). Create it when the owner states how they like to work in general."
    }

    # Search (chunk 6): give the AI the exact command, and refresh the index in the background.
    $find = Join-Path $PSScriptRoot 'find_v1.ps1'
    Add-Part 65 "Search step: powershell -NoProfile -ExecutionPolicy Bypass -File `"$find`" -Project `"$cwd`" -Words `"<key words>`" [-Tag <tag>]"
    if ($src -eq 'startup' -or $src -eq 'clear') {
      Start-Process -FilePath 'powershell' -WindowStyle Hidden -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$find`"", '-Project', "`"$cwd`"", '-Index')
      # D33: bring in Codex chats that ran in this project (background). Audit 12-21: also this project's Claude chats
      # that weren't saved (still open, or the app closed first) or have no readable copy.
      $sv = Join-Path $PSScriptRoot 'save_v2.ps1'
      $me = if ($in.session_id) { ([string]$in.session_id) -replace '[^A-Za-z0-9-]', '' } else { 'none' }
      Start-Process -FilePath 'powershell' -WindowStyle Hidden -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$sv`"", '-ImportCodex', '-CatchUp', '-Current', $me, '-Project', "`"$cwd`"")
      # D33: keep a copy of the tools inside the base, so Codex and others can search and save too.
      $td = Join-Path $cwd 'BotBoard\tools'
      New-Item -ItemType Directory -Force -Path $td | Out-Null
      foreach ($tn in @('find_v1.ps1', 'save_v2.ps1', 'nv_common.ps1', 'score_card.ps1', 'progress.ps1', 'review_packet.ps1', 'tidy_v1.ps1', 'retire_v1.ps1')) {
        $s1 = Join-Path $PSScriptRoot $tn; $d1 = Join-Path $td $tn
        if ((Test-Path -LiteralPath $s1) -and (-not (Test-Path -LiteralPath $d1) -or (Get-FileHash -LiteralPath $s1).Hash -ne (Get-FileHash -LiteralPath $d1).Hash)) {
          Copy-Item -LiteralPath $s1 -Destination $d1 -Force
        }
      }
    }

    # No lost endings (D27 fix 4, D33): files changed after the newest catch-up note, by any AI or by hand.
    if ($src -ne 'compact' -and $src -ne 'resume') {
      $cu = Join-Path $cwd 'BotBoard\CATCH_UP.md'
      # A catch-up file with no real note yet (just set up) has the template's date: comparing against it would
      # blame the owner for every file in the project (walkthrough 12-20). No note yet -> no check.
      $hasNote = (Test-Path -LiteralPath $cu) -and [bool](Select-String -LiteralPath $cu -Pattern '^## (?!\{)' -Quiet)
      if ($hasNote) {
        $noteAt = (Get-Item -LiteralPath $cu).LastWriteTime
        $cutoff = $noteAt.AddMinutes(2)
        $nvDir = (Join-Path $cwd 'BotBoard').TrimEnd('\') + '\'
        $changed = New-Object System.Collections.Generic.List[string]; $last = $null
        $sw = [Diagnostics.Stopwatch]::StartNew(); $seen = 0
        # Walk folder by folder and stop at the limit (a full listing first would ignore the limit: review finding 10).
        $skipDirs = @('BotBoard', '.git', 'node_modules', '.venv', '__pycache__')
        $todo = New-Object System.Collections.Generic.Stack[string]; $todo.Push($cwd)
        while ($todo.Count -gt 0 -and $seen -le 5000 -and $sw.ElapsedMilliseconds -le 1500) {   # big folders: stop looking, never slow the chat
          $d = $todo.Pop()
          try { foreach ($sd in [IO.Directory]::EnumerateDirectories($d)) { if ($skipDirs -notcontains [IO.Path]::GetFileName($sd)) { $todo.Push($sd) } } } catch {}
          try {
            foreach ($fp in [IO.Directory]::EnumerateFiles($d)) {
              $seen++; if ($seen -gt 5000) { break }
              $nm = [IO.Path]::GetFileName($fp)
              if ($nm -in @('AGENTS.md', 'CLAUDE.md')) { continue }
              $wt = [IO.File]::GetLastWriteTime($fp)
              if ($wt -gt $cutoff) { $changed.Add($fp.Substring($cwd.TrimEnd('\').Length + 1)); if (-not $last -or $wt -gt $last) { $last = $wt } }
            }
          } catch {}
        }
        # Did an AI change files since the note? Claude's changes are in guard_log; Codex chats are saved copies.
        $aiSince = $false
        $gl = Join-Path $cwd 'BotBoard\guard_log.txt'
        if (Test-Path -LiteralPath $gl) {
          foreach ($l in [IO.File]::ReadAllLines($gl)) {
            if ($l -match '^(\d{4}-\d\d-\d\d \d\d:\d\d:\d\d) (copy kept|new file):') { try { if ([datetime]$Matches[1] -gt $cutoff) { $aiSince = $true; break } } catch {} }
          }
        }
        if (-not $aiSince) {
          $sc = Join-Path $cwd 'BotBoard\saved_chats'
          if (Test-Path -LiteralPath $sc) { if (Get-ChildItem -LiteralPath $sc -Filter 'codex_*.jsonl' -ErrorAction SilentlyContinue | Where-Object { $_.LastWriteTime -gt $cutoff } | Select-Object -First 1) { $aiSince = $true } }
        }
        if ($changed.Count -gt 0 -and -not $aiSince) {
          # Probably the owner's own edits (review finding 11): mention them, don't call it a missing note.
          $list = ($changed | Select-Object -First 5) -join ', '
          Add-Part 22 "CHANGED SINCE THE LAST NOTE (no AI change is on record, so probably the owner): $($changed.Count) file(s): $list. Mention it in a few words in your first line (`"You changed X since last time.`"); write no note unless asked."
        }
        elseif ($changed.Count -gt 0) {
          $list = ($changed | Select-Object -First 5) -join ', '
          Add-Part 22 "LAST CHAT LEFT NO NOTE: $($changed.Count) file(s) changed after the newest catch-up note ($($noteAt.ToString('yyyy-MM-dd h:mm tt')); last change $($last.ToString('h:mm tt'))): $list. In your first line say `"Last chat left no note; I wrote one from the record.`" Then write the note from those files, BotBoard\guard_log.txt and the newest chat in BotBoard\saved_chats\ (Claude or Codex). An 'asked' line in the log only means a box was shown: before you write that something was deleted or sent, check. Mark it unconfirmed."
        }
      }
    }

    # Put the note together. Short parts always go in whole; long ones share what's left, most important first.
    $size = { param($s) [Text.Encoding]::UTF8.GetByteCount($s) + 2 }
    $left = $limit - 500   # room for the list of what was shortened
    $short = New-Object System.Collections.Generic.List[string]
    foreach ($q in $parts) { if (-not $q.More) { $left -= (& $size $q.T) } }
    foreach ($q in ($parts | Where-Object { $_.More } | Sort-Object O)) {
      $room = [Math]::Min($q.Cap, $left)
      if ((& $size $q.T) -gt $room) {
        $tail = "(NOT ALL OF IT. The rest is in $($q.More). Until you've read it, don't say what it does or doesn't hold.)"
        $short.Add($q.More)
        $room -= (& $size $tail); $keepL = New-Object System.Collections.Generic.List[string]; $used = 0
        foreach ($l in $q.T.Split("`n")) {
          $n = [Text.Encoding]::UTF8.GetByteCount($l) + 1
          if ($used + $n -gt $room) {   # one very long line: keep the start of it
            if ($room - $used -gt 200) { $keepL.Add($l.Substring(0, [Math]::Min($l.Length, [int](($room - $used) / 3))) + '...') }
            break
          }
          $keepL.Add($l); $used += $n
        }
        $q.T = ($keepL -join "`n").TrimEnd() + "`n" + $tail
      }
      $left -= (& $size $q.T)
    }
    if ($short.Count) { Add-Part 11 "FIRST, before you answer: parts of this note didn't fit. Open and read in full: $($short -join '; ')." }
    $ctx = (($parts | Sort-Object O | ForEach-Object { $_.T }) -join "`n`n")
  } else {
    $ctx = 'BotBoard is installed, but this folder has no Bot Board yet. If the user wants one, offer: "Set up my project".'
    $msg = $null
  }
  $out = @{ hookSpecificOutput = @{ hookEventName = 'SessionStart'; additionalContext = $ctx } }
  if ($msg) { $out.systemMessage = $msg }
  $json = $out | ConvertTo-Json -Compress -Depth 5
  [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
  [Console]::Out.Write($json)
} catch {}
exit 0
