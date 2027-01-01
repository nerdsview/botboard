# NerdsView save step, version 2 (chunk 5 + D33). Every chat ends up in BotBoard\saved_chats\, readable and tagged.
#  - Claude: runs before condensing and when a chat ends (the after-reply save was dropped 12-19, D40: ~1 s per reply).
#    A Stop event still works if someone wires it back (at most every 30 minutes).
#    The fast part copies the chat record; the slow part runs in the background and never delays the chat.
#  - Codex:  -ImportCodex -Project <folder> copies in Codex chats that ran in this project (from Codex's own records).
#  - -CatchUp -Project <folder>: at each chat start, saves this project's Claude chats that weren't saved yet (still
#    open, or the app closed before the end-of-chat save) and makes any readable copy that is missing (audit 12-21:
#    two app chats were saved 9 hours late, and their readable copies never got made, so search couldn't see them).
#    Only chats used since the Bot Board was set up; older ones are never brought in unasked.
#  - -Redo (with -CatchUp, once after an update): makes every Claude chat's readable copy again. Copies from before 12-27 have
#    none of the owner's words when the chat came through a Claude Project.
#  - -Extract (background): writes the readable version with a header, then rebuilds saved_chats\INDEX.md.
# PowerShell 5.1 only. Errors go to saved_chats\save_errors.txt and never break a chat.
param([string]$Extract, [string]$Out, [string]$Kind = 'Claude', [string]$Why = '', [string]$Project,
      [string]$Queue, [switch]$ImportCodex, [switch]$CatchUp, [switch]$Redo, [string]$Current = '', [int]$Days = 60, [int]$EveryMinutes = 30)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'nv_common.ps1')
$utf8 = New-Object Text.UTF8Encoding $false

function Write-Err([string]$dir, [string]$msg) {
  try { Add-Content -LiteralPath (Join-Path $dir 'save_errors.txt') -Value ("{0} {1}" -f (Get-Date -Format 's'), $msg) } catch {}
}

function Start-Bg([string[]]$argList) {
  Start-Process -FilePath 'powershell' -WindowStyle Hidden -ArgumentList (@('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"") + $argList)
}

function Update-ChatIndex([string]$dir) {
  $rows = @()
  foreach ($f in (Get-ChildItem -LiteralPath $dir -Filter *.md | Where-Object { $_.Name -ne 'INDEX.md' })) {
    $h = @{ started = ''; ai = ''; saved = ''; tags = ''; first = '' }
    foreach ($l in (Get-Content -LiteralPath $f.FullName -TotalCount 6 -Encoding UTF8)) {
      if ($l -match '^# Chat: (\S+), started (.+)$') { $h.ai = $Matches[1]; $h.started = $Matches[2] }
      elseif ($l -match '^Last saved: (.+)$') { $h.saved = $Matches[1] }
      elseif ($l -match '^Tags \(auto\): (.*)$') { $h.tags = $Matches[1] }
      elseif ($l -match '^Started with: (.*)$') { $h.first = $Matches[1] }
    }
    if (-not $h.ai) {   # saved by version 1: no header
      $h.ai = 'Claude'; $h.started = $f.CreationTime.ToString('yyyy-MM-dd h:mm tt'); $h.saved = $f.LastWriteTime.ToString('yyyy-MM-dd h:mm tt')
      $o1 = Select-String -LiteralPath $f.FullName -Pattern '^\*\*Owner:\*\* (.+)$' | Select-Object -First 1
      if ($o1) { $h.first = $o1.Matches[0].Groups[1].Value; if ($h.first.Length -gt 100) { $h.first = $h.first.Substring(0, 100) + '...' } }
    }
    $sortKey = try { [datetime]::Parse($h.started) } catch { $f.LastWriteTime }
    $rows += [pscustomobject]@{ K = $sortKey; Line = "| $($h.started) | $($h.ai) | $($h.tags) | $($h.first -replace '\|', '/') | ``$($f.Name)`` | $($h.saved) |" }
  }
  $sb = New-Object System.Text.StringBuilder
  [void]$sb.AppendLine('# Saved chats (made by the save step; do not edit by hand)').AppendLine()
  [void]$sb.AppendLine('Every chat on this project, from every AI. Full records (.jsonl) sit beside each readable file. Oldest first.').AppendLine()
  [void]$sb.AppendLine('| Started | AI | Tags (auto) | Started with | Readable | Last saved |').AppendLine('|---|---|---|---|---|---|')
  foreach ($r in ($rows | Sort-Object K)) { [void]$sb.AppendLine($r.Line) }
  for ($try = 1; $try -le 5; $try++) {
    try { [IO.File]::WriteAllText((Join-Path $dir 'INDEX.md'), $sb.ToString(), $utf8); break }
    catch { if ($try -eq 5) { throw }; Start-Sleep -Milliseconds (300 * $try) }
  }
}

# ---------------- Background: readable version + index
function Convert-Chat([string]$Extract, [string]$Out, [string]$Kind, [string]$Why) {
  $dir = Split-Path $Extract
  try {
    $body = New-Object System.Text.StringBuilder
    $first = $null; $startedAt = $null; $seenIds = @{}
    # Share read/write/delete so a later save can overwrite this file while we read it (review finding 2).
    $fs = New-Object IO.FileStream($Extract, [IO.FileMode]::Open, [IO.FileAccess]::Read, ([IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete))
    $reader = New-Object IO.StreamReader($fs, [Text.Encoding]::UTF8)
    try {
      while (($line = $reader.ReadLine()) -ne $null) {
        if ($line.Length -lt 20) { continue }
        if ($Kind -eq 'Codex') {
          if ($line -notmatch '"type":"(response_item|session_meta)"') { continue }
          try { $o = $line | ConvertFrom-Json } catch { continue }
          if ($o.type -eq 'session_meta') { try { $startedAt = [datetime]$o.payload.timestamp } catch {}; continue }
          if ($o.payload.type -ne 'message' -or ($o.payload.role -ne 'user' -and $o.payload.role -ne 'assistant')) { continue }
          $role = $o.payload.role
          $texts = @($o.payload.content | Where-Object { $_.text } | ForEach-Object { [string]$_.text })
        } else {
          if ($line -notmatch '"type":"(user|assistant)"') { continue }
          try { $o = $line | ConvertFrom-Json } catch { continue }
          if (-not $startedAt -and $o.timestamp) { try { $startedAt = [datetime]$o.timestamp } catch {} }
          $role = [string]$o.type
          $content = $o.message.content
          $texts = @()
          if ($content -is [string]) { $texts += $content }
          else {
            foreach ($c in $content) {
              if ($c.type -eq 'text' -and $c.text) { $texts += [string]$c.text }
              # In a Claude Project the answer goes out through the Project's own tool, not as plain text.
              elseif ($c.type -eq 'tool_use' -and $c.name -match '__(post_message|send_message)$' -and -not $c.input.live_status) { $sent = [string]$c.input.text + [string]$c.input.message; if ($sent) { $texts += "(sent to the Project) $sent" } }
            }
          }
        }
        foreach ($t in $texts) {
          if ($role -eq 'user') {
            # The owner's own words, taken out of what the app wraps around them (12-27).
            $ow = Get-OwnerWords $t
            if ($ow.Other.Trim()) { $ox = $ow.Other.Trim(); if ($ox.Length -gt 1500) { $ox = $ox.Substring(0, 1500) + '...' }; [void]$body.AppendLine("**From another chat in the Project:** $ox").AppendLine() }
            foreach ($it in $ow.Items) {
              if ($it.Id) { if ($seenIds.ContainsKey($it.Id)) { continue }; $seenIds[$it.Id] = 1 }
              if (-not $first -and -not $ow.Relay) { $first = ($it.Text -replace '\s+', ' ').Trim() }
              [void]$body.AppendLine("**Owner:** $($it.Text)").AppendLine()
            }
            continue
          }
          [void]$body.AppendLine("**AI ($Kind):** $t").AppendLine()
        }
      }
    } finally { $reader.Dispose() }
    if (-not $first) { $first = '(no owner message found)' }
    if ($first.Length -gt 100) { $first = $first.Substring(0, 100) + '...' }
    if (-not $startedAt) { $startedAt = (Get-Item -LiteralPath $Extract).CreationTime }
    $tags = Get-AutoTags $body.ToString() (Get-TagList (Split-Path $dir))
    $head = "# Chat: $Kind, started $($startedAt.ToLocalTime().ToString('yyyy-MM-dd h:mm tt'))`n" +
            "Last saved: $(Get-Date -Format 'yyyy-MM-dd h:mm tt') ($Why)`n" +
            "Tags (auto): $($tags -join ', ')`n" +
            "Started with: $first`n`n---`n`n"
    [IO.File]::WriteAllText($Out, $head + $body.ToString(), $utf8)
  } catch { Write-Err $dir $_.Exception.Message }
}

if ($Extract) {
  Convert-Chat $Extract $Out $Kind $Why
  try { Update-ChatIndex (Split-Path $Extract) } catch { Write-Err (Split-Path $Extract) $_.Exception.Message }
  exit 0
}
# A queue of chats (Codex import): one background process, one index rebuild at the end (review finding 23).
if ($Queue) {
  $dir = Split-Path $Queue
  try {
    foreach ($l in [IO.File]::ReadAllLines($Queue)) { $q = $l.Split('|'); if ($q.Count -ge 2) { Convert-Chat $q[0] $q[1] 'Codex' 'imported from Codex' } }
    Remove-Item -LiteralPath $Queue -ErrorAction SilentlyContinue
    Update-ChatIndex $dir
  } catch { Write-Err $dir $_.Exception.Message }
  exit 0
}


# ---------------- Catch up: Claude chats of this project that aren't saved, and missing readable copies
if ($CatchUp) {
  $base = Join-Path $Project 'BotBoard'
  if (Test-Path -LiteralPath (Join-Path $base 'START_PAGE.md')) {
    $dir = Join-Path $base 'saved_chats'
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    try {
      $proj = [IO.Path]::GetFullPath($Project).TrimEnd('\')
      $setUp = (Get-Item -LiteralPath $base).CreationTime
      # Claude keeps each folder's chats under projects\<the folder's path, with every other character as ->.
      $root = Join-Path $(if ($env:CLAUDE_CONFIG_DIR) { $env:CLAUDE_CONFIG_DIR } else { Join-Path $HOME '.claude' }) 'projects'
      $slug = $proj -replace '[^A-Za-z0-9]', '-'
      foreach ($pd in @(Get-ChildItem -LiteralPath $root -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -ieq $slug -or $_.Name.StartsWith("$slug-", [StringComparison]::OrdinalIgnoreCase) })) {
        foreach ($f in @(Get-ChildItem -LiteralPath $pd.FullName -File -Filter '*.jsonl')) {
          if ($f.LastWriteTime -lt $setUp -or ($Current -and $f.BaseName -ieq $Current)) { continue }
          $id = $f.BaseName -replace '[^A-Za-z0-9-]', ''; $id8 = if ($id.Length -ge 8) { $id.Substring(0, 8) } else { $id }
          $have = Get-ChildItem -LiteralPath $dir -Filter "claude_*_$id8.jsonl" -ErrorAction SilentlyContinue | Select-Object -First 1
          if ($have -and $have.Length -eq $f.Length) { continue }   # already saved
          # The folder name can't tell "Book Club\x" from "Book Club x": the chat's own record says where it ran.
          $where = ''
          foreach ($l in @(Get-Content -LiteralPath $f.FullName -TotalCount 40 -Encoding UTF8)) { if ($l -match '"cwd":"((?:[^"\\]|\\.)*)"') { $where = $Matches[1]; try { $where = [string](('"' + $where + '"') | ConvertFrom-Json) } catch { $where = $where.Replace('\\', '\') }; $where = $where.TrimEnd('\'); break } }
          if (-not ($where -ieq $proj -or $where.StartsWith($proj + '\', [StringComparison]::OrdinalIgnoreCase))) { continue }
          $dest = if ($have) { $have.FullName } else { Join-Path $dir ("claude_{0}_{1}.jsonl" -f $f.CreationTime.ToString('yyyy-MM-dd'), $id8) }
          try { Copy-Item -LiteralPath $f.FullName -Destination $dest -Force; (Get-Item -LiteralPath $dest).LastWriteTime = Get-Date } catch { Write-Err $dir "catch-up: $($f.Name): $($_.Exception.Message)" }
        }
      }
      # Readable copies: made for any saved chat that has none, or an older one.
      $n = 0
      foreach ($s in @(Get-ChildItem -LiteralPath $dir -File -Filter '*.jsonl' | Where-Object { $_.Name -match '^(claude|codex)_' })) {
        if ($Current -and $s.BaseName.EndsWith('_' + $Current.Substring(0, [Math]::Min(8, $Current.Length)))) { continue }
        $md = [IO.Path]::ChangeExtension($s.FullName, '.md')
        if ((Test-Path -LiteralPath $md) -and (Get-Item -LiteralPath $md).LastWriteTime -ge $s.LastWriteTime -and -not ($Redo -and $s.Name -like 'claude_*')) { continue }
        if ($s.Name -like 'codex_*') { Convert-Chat $s.FullName $md 'Codex' 'imported from Codex' } else { Convert-Chat $s.FullName $md 'Claude' 'caught up when the next chat started' }
        $n++
      }
      if ($n) { Update-ChatIndex $dir; Write-Output "Caught up $n chat(s)." }
    } catch { Write-Err $dir "catch-up: $($_.Exception.Message)" }
  }
  if (-not $ImportCodex) { exit 0 }
}

# ---------------- Codex import
if ($ImportCodex) {
  $base = Join-Path $Project 'BotBoard'
  if (-not (Test-Path -LiteralPath (Join-Path $base 'START_PAGE.md'))) { exit 0 }
  $dir = Join-Path $base 'saved_chats'
  New-Item -ItemType Directory -Force -Path $dir | Out-Null
  try {
    $ch = if ($env:CODEX_HOME) { $env:CODEX_HOME } else { Join-Path $HOME '.codex' }
    $root = Join-Path $ch 'sessions'
    if (-not (Test-Path -LiteralPath $root)) { exit 0 }
    $proj = [IO.Path]::GetFullPath($Project).TrimEnd('\')
    $since = (Get-Date).AddDays(-$Days)
    # Only chats used since the Bot Board was set up, like the Claude ones (review 12-24: a 40-day-old one came in unasked).
    $setUp = (Get-Item -LiteralPath $base).CreationTime; if ($setUp -gt $since) { $since = $setUp }
    $n = 0; $jobs = @()
    foreach ($f in (Get-ChildItem -LiteralPath $root -Recurse -Filter 'rollout-*.jsonl' | Where-Object { $_.LastWriteTime -ge $since })) {
      $meta = $null
      try { $meta = (Get-Content -LiteralPath $f.FullName -TotalCount 1 -Encoding UTF8) | ConvertFrom-Json } catch { continue }
      if (-not $meta -or $meta.type -ne 'session_meta' -or -not $meta.payload.cwd) { continue }
      $cwd = ([string]$meta.payload.cwd).TrimEnd('\')
      if (-not ($cwd -ieq $proj -or $cwd.StartsWith($proj + '\', [StringComparison]::OrdinalIgnoreCase))) { continue }
      $id = ([string]$meta.payload.id) -replace '[^A-Za-z0-9-]', ''
      $id8 = if ($id.Length -ge 8) { $id.Substring($id.Length - 8) } else { $id }
      $day = try { ([datetime]$meta.payload.timestamp).ToLocalTime().ToString('yyyy-MM-dd') } catch { $f.LastWriteTime.ToString('yyyy-MM-dd') }
      $dest = Join-Path $dir "codex_${day}_$id8.jsonl"
      if ((Test-Path -LiteralPath $dest) -and ((Get-Item -LiteralPath $dest).Length -eq $f.Length)) { continue }   # unchanged
      Copy-Item -LiteralPath $f.FullName -Destination $dest -Force
      $jobs += "$dest|$([IO.Path]::ChangeExtension($dest, '.md'))"
      $n++
    }
    if ($jobs.Count) {
      $qf = Join-Path $dir ('import_queue_{0}.txt' -f (Get-Date -Format 'HHmmssfff'))
      [IO.File]::WriteAllLines($qf, [string[]]$jobs, $utf8)
      Start-Bg @('-Queue', "`"$qf`"")
    }
    if ($n -gt 0) { Write-Output "Imported $n Codex chat(s)." }
  } catch { Write-Err $dir $_.Exception.Message }
  exit 0
}

# ---------------- Claude step (before condensing, chat end)
try {
  $in = (New-Object IO.StreamReader([Console]::OpenStandardInput(), (New-Object Text.UTF8Encoding $false))).ReadToEnd() | ConvertFrom-Json
  $cwd = Find-NvProject $(if ($in.cwd) { [string]$in.cwd } else { (Get-Location).Path })   # also when the chat ends in a subfolder
  if (-not $cwd) { exit 0 }
  $base = Join-Path $cwd 'BotBoard'
  $dir = Join-Path $base 'saved_chats'
  New-Item -ItemType Directory -Force -Path $dir | Out-Null
  $ev = [string]$in.hook_event_name
  $tp = [string]$in.transcript_path
  if (-not $tp -or -not (Test-Path -LiteralPath $tp)) { Write-Err $dir "no chat record was given ($ev); nothing saved"; exit 0 }
  $sid = ([string]$in.session_id) -replace '[^A-Za-z0-9-]', ''
  if (-not $sid) { $sid = [IO.Path]::GetFileNameWithoutExtension($tp) -replace '[^A-Za-z0-9-]', '' }
  $sid8 = if ($sid.Length -ge 8) { $sid.Substring(0, 8) } else { $sid }
  $existing = Get-ChildItem -LiteralPath $dir -Filter "claude_*_$sid8.jsonl" -ErrorAction SilentlyContinue | Select-Object -First 1
  if ($ev -eq 'Stop' -and $existing -and $existing.LastWriteTime -gt (Get-Date).AddMinutes(-$EveryMinutes)) { exit 0 }   # saved recently
  $why = switch ($ev) {
    'PreCompact' { if ($in.trigger -eq 'manual') { 'before condensing, on request' } else { 'before condensing' } }
    'SessionEnd' { 'chat ended' }
    'Stop'       { "every $EveryMinutes minutes" }
    default      { $ev }
  }
  $dest = if ($existing) { $existing.FullName } else { Join-Path $dir ("claude_{0}_{1}.jsonl" -f (Get-Date -Format 'yyyy-MM-dd'), $sid8) }
  for ($try = 1; $try -le 3; $try++) {
    try { Copy-Item -LiteralPath $tp -Destination $dest -Force; break }
    catch { if ($try -eq 3) { throw }; Start-Sleep -Milliseconds 700 }
  }
  (Get-Item -LiteralPath $dest).LastWriteTime = Get-Date   # a copy keeps the source's time; the 30-minute check needs ours
  Start-Bg @('-Extract', "`"$dest`"", '-Out', "`"$([IO.Path]::ChangeExtension($dest, '.md'))`"", '-Kind', 'Claude', '-Why', "`"$why`"")
  if ($ev -eq 'SessionEnd') {
    # The day's work is backed up and searchable the same day (12-27), and this chat's small notes in the temp folder go.
    try { Start-NvBackup $cwd 'a chat ended' -AtEnd } catch { Write-Err $dir "backup at the end of a chat: $($_.Exception.Message)" }
    try { Start-Process -FilePath 'powershell' -WindowStyle Hidden -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$(Join-Path $PSScriptRoot 'find_v1.ps1')`"", '-Project', (Format-NvArg $cwd), '-Index') } catch {}
    foreach ($k in 'first', 'said', 'rules', 'plan', 'back') { $cf = Get-ChatFile $k $sid; if ($cf -and [IO.File]::Exists($cf)) { try { [IO.File]::Delete($cf) } catch {} } }
  }
  if ($ev -eq 'PreCompact') {
    # A backup too, with this chat in it (12-25): in the background, at most every 30 minutes.
    try { Start-NvBackup $cwd 'before a chat was condensed' -BeforeCondense } catch { Write-Err $dir "backup before condensing: $($_.Exception.Message)" }
    # What this step prints becomes instructions for the summary Claude writes of the chat.
    [Console]::OutputEncoding = $utf8
    [Console]::Out.Write("This chat belongs to a project with a Bot Board. In the summary, keep: the owner's requests, decisions, corrections and rules in their exact words; what is done, what is half-done and the next step; what you assumed and what was not checked; questions still waiting for the owner; file names, numbers and links that are still needed. Shorten finished work and wrong turns to a line each, but keep that they were tried and why they were dropped. End the summary with this line: The full chat is saved in BotBoard\saved_chats\$([IO.Path]::GetFileNameWithoutExtension($dest)).md")
  }
} catch {
  try { Write-Err (Join-Path $base 'saved_chats') $_.Exception.Message } catch {}
}
exit 0
