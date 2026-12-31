# BotBoard board renewal (12-27). An update used to reach only new projects: a Bot Board that was already set up kept its old rules.
# Loaded by the start step (dot-source this file). ASCII-only; PowerShell 5.1.
#   Update-NvBoard:  once per version. Pages the owner never changed (still exactly as some earlier version shipped them) are swapped for the
#                    new ones; on the start page, part by part, keeping its tags line. A copy of each old one is kept, so "Put it back" works.
#                    A page or part that anyone changed is left alone, and so is one that isn't saved as plain UTF-8 text.
#   Clear-NvExamples: takes our own "{...}" example line or entry off a page once it holds a real one. Only lines exactly as we shipped them.
# templates\page_versions.txt: line 1 "version <n>", then for every version shipped so far "<page>|<part or *>|<fingerprint>|<first version>",
# and "<page>|{}|<fingerprint>|<first version>" for each example line.

function Get-NvPrint([string]$t) {
  $s = ($t.Replace("`r`n", "`n").Replace("`r", "`n") -replace '[ \t]+(?=\n|$)', '').Trim()
  $h = [Security.Cryptography.SHA256]::Create().ComputeHash([Text.Encoding]::UTF8.GetBytes($s))
  return [BitConverter]::ToString($h).Replace('-', '').Substring(0, 16).ToLowerInvariant()
}
# A page as its parts: what stands above the first "## ", then each "## " part. The tags line doesn't count: it is the owner's.
function Split-NvParts([string]$t) {
  $o = New-Object System.Collections.Generic.List[object]; $cur = [pscustomobject]@{ Name = ''; Lines = (New-Object System.Collections.Generic.List[string]) }; $o.Add($cur)
  foreach ($l in $t.Replace("`r`n", "`n").Split("`n")) {
    if ($l -match '^## ') { $cur = [pscustomobject]@{ Name = $l.Trim(); Lines = (New-Object System.Collections.Generic.List[string]) }; $o.Add($cur) }
    $cur.Lines.Add($l)
  }
  return ,$o
}
function Get-NvPartPrint($part) { return (Get-NvPrint ((@($part.Lines) | Where-Object { $_ -notmatch '^\*\*Tags:\*\*' }) -join "`n")) }

# The page keeps its own time: "what changed since the last note" goes by the note page's time, and an update isn't a change by anyone.
function Set-NvPage([string]$f, [string]$t) { $w = [IO.File]::GetLastWriteTime($f); $b3 = [IO.File]::ReadAllBytes($f); $bom = ($b3.Length -ge 3 -and $b3[0] -eq 239 -and $b3[1] -eq 187 -and $b3[2] -eq 191); [IO.File]::WriteAllText($f, $t, (New-Object Text.UTF8Encoding $bom)); try { [IO.File]::SetLastWriteTime($f, $w) } catch {} }

# Is it UTF-8? A page saved another way (an old Notepad, Set-Content) would lose its accents when written back.
function Test-NvUtf8([string]$f) {
  # Opened the way Read-NvText does: a page open in Word can be read, and must not look "changed by someone" (review 12-29).
  try {
    $s = New-Object IO.FileStream($f, [IO.FileMode]::Open, [IO.FileAccess]::Read, ([IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete)); $m = New-Object IO.MemoryStream
    try { $s.CopyTo($m) } finally { $s.Dispose() }
    [void](New-Object Text.UTF8Encoding($false, $true)).GetString($m.ToArray()); return $true
  } catch { return $false }
}

# Can it be written right now?
function Test-NvFree([string]$f) { try { [IO.File]::Open($f, 'Open', 'ReadWrite', 'ReadWrite').Dispose(); return $true } catch { return $false } }

function Update-NvBoard([string]$project, [string]$templates) {
  $r = [pscustomobject]@{ Version = ''; Was = ''; New = @(); Kept = @() }
  $base = Join-Path $project 'BotBoard'; $utf8 = New-Object Text.UTF8Encoding $false
  $list = Join-Path $templates 'page_versions.txt'
  if (-not [IO.File]::Exists($list)) { return $r }
  $lines = Read-NvLines $list; $ver = ($lines[0] -replace '^version\s+', '').Trim()
  $vf = Join-Path $base 'board_version.txt'; if ([IO.File]::Exists($vf)) { $r.Was = (Read-NvText $vf).Trim() }
  if ($r.Was -eq $ver) { return $r }
  $was = [version]'0.1.9'; if ($r.Was) { try { $was = [version]$r.Was } catch {} }   # no version kept yet = before 0.2.0
  $known = @{}; $since = @{}   # $since: the first version that had this part
  foreach ($l in $lines) {
    $c = $l.Split('|'); if ($c.Count -ne 4) { continue }
    $known["$($c[0])|$($c[1])|$($c[2])"] = 1
    try { $v1 = [version]$c[3].Trim(); $k1 = "$($c[0])|$($c[1])"; if (-not $since[$k1] -or $v1 -lt $since[$k1]) { $since[$k1] = $v1 } } catch {}
  }
  $bad = $false
  $pages = @('AGENTS.md', 'CLAUDE.md') + @(Get-ChildItem -LiteralPath (Join-Path $templates 'home_base') -Recurse -File -Filter *.md | ForEach-Object { $_.FullName.Substring($templates.TrimEnd('\').Length + 1) })
  foreach ($rel in $pages) {
    try {
      $new = Join-Path $templates $rel
      $mine = if ($rel -like 'home_base\*') { Join-Path $base $rel.Substring(10) } else { Join-Path $project $rel }
      if (-not [IO.File]::Exists($new)) { continue }
      if (-not [IO.File]::Exists($mine)) {
        # A page added since. The two pages in the project folder are the owner's choice (they may have been taken out).
        # A helper card comes only when it's newer than this board; one it had and lost, or a board
        # without the Helpers folder: the owner took them out.
        if ($rel -like 'home_base\*' -and ($rel -notlike '*\Helpers\*' -or ([IO.Directory]::Exists((Join-Path $base 'Helpers')) -and $since["$rel|*"] -and $since["$rel|*"] -gt $was))) { New-Item -ItemType Directory -Force -Path (Split-Path $mine -Parent) | Out-Null; [IO.File]::WriteAllText($mine, (Read-NvText $new), $utf8); $r.New += $rel.Substring(10) }
        continue
      }
      if (-not (Test-NvUtf8 $mine)) { if ($rel -notlike '*\PLAN.md') { $r.Kept += ($rel -replace '^home_base\\', '') }; continue }
      $tm = Read-NvText $mine; $tn = Read-NvText $new
      if ((Get-NvPrint $tm) -eq (Get-NvPrint $tn)) { continue }
      # Locked by the owner (read-only)? It stays as it is; without this it got one more copy at every start (audit 12-28).
      if ((New-Object IO.FileInfo $mine).IsReadOnly) { $r.Kept += "$($rel -replace '^home_base\\', '') (it's read-only)"; continue }
      if (-not (Test-NvFree $mine)) { $bad = $true; continue }   # open in another program: next time, and no copy yet
      $short = $rel -replace '^home_base\\', ''; $out = $null; $left = $false
      if ($known.ContainsKey("$rel|*|$(Get-NvPrint $tm)")) {
        $out = $tn
        # A project that has been going for a while isn't put back to "planning" by an update.
        if ($rel -like '*\PLAN.md') { $out = $out.Replace('**Now:** planning', '**Now:** under way') }
      }
      elseif ($rel -like '*\START_PAGE.md') {
        $pn = Split-NvParts $tn; $pm = Split-NvParts $tm; $tags = @($tm.Replace("`r`n", "`n").Split("`n") | Where-Object { $_ -match '^\*\*Tags:\*\*' })[0]
        $sb = New-Object System.Collections.Generic.List[string]; $did = 0; $have = @($pm | ForEach-Object { $_.Name })
        foreach ($p in $pm) {
          $n = $null; if ($p.Name) { $n = @($pn | Where-Object { $_.Name -eq $p.Name })[0] }
          # Parts the new page has just before this one, and this page doesn't: only those made since. One it had and lost, the owner took out.
          if ($n) { for ($i = $pn.IndexOf($n) - 1; $i -ge 0 -and $pn[$i].Name -and $have -notcontains $pn[$i].Name; $i--) { if (-not $since["$rel|$($pn[$i].Name)"] -or $since["$rel|$($pn[$i].Name)"] -le $was) { continue }; foreach ($l in $pn[$i].Lines) { $sb.Add($l) }; $did++ } }
          if ($n -and (Get-NvPartPrint $p) -ne (Get-NvPartPrint $n) -and $known.ContainsKey("$rel|$($p.Name)|$(Get-NvPartPrint $p)")) {
            foreach ($l in $n.Lines) { $sb.Add($(if ($l -match '^\*\*Tags:\*\*' -and $tags) { $tags } else { $l })) }; $did++
          } else { if ($n -and $p.Name -ne '## Where things stand' -and (Get-NvPartPrint $p) -ne (Get-NvPartPrint $n)) { $left = $true }; foreach ($l in $p.Lines) { $sb.Add($l) } }
        }
        if ($did) { $out = $sb -join "`n" }
      }
      elseif ($rel -match '\\(Rules|How we do things|Helpers)\\' -or $rel -notlike 'home_base\*') { $left = $true }   # a rules page someone changed
      if ($left) { $r.Kept += $(if ($null -ne $out) { "part of $short" } else { $short }) }
      if ($null -ne $out) {
        if (-not (Save-NvCopy $base $mine)) { $bad = $true; continue }
        if ((Read-NvText $mine) -cne $tm) { $bad = $true; continue }   # changed this very moment by someone else: next time
        Set-NvPage $mine $out; $r.New += $short
      }
    } catch { $bad = $true }
  }
  if (-not $bad) { [IO.File]::WriteAllText($vf, $ver, $utf8) }
  $r.Version = $ver
  return $r
}

function Clear-NvExamples([string]$base, [string]$templates) {
  $done = @(); $list = Join-Path $templates 'page_versions.txt'; if (-not [IO.File]::Exists($list)) { return $done }
  $ours = @{}; foreach ($l in (Read-NvLines $list)) { $c = $l.Split('|'); if ($c.Count -eq 4 -and $c[1] -eq '{}') { $ours["$($c[0])|$($c[2])"] = 1 } }
  foreach ($pg in @('PLAN.md', 'CATCH_UP.md', 'DECISIONS.md', 'RULED_OUT.md', 'LESSONS.md', 'MADE.md', 'FOLLOW_UPS.md', 'SOURCES.md', 'WAITING.md', 'PROJECT_WORDS.md', 'How we do things\What chats can do here.md')) {
    try {
      $f = Join-Path $base $pg; if (-not [IO.File]::Exists($f)) { continue }
      $t = Read-NvText $f; if ($t -notmatch '(?m)^(\||## |- )[^\n]*\{[^}\n]*\}' -or -not (Test-NvUtf8 $f)) { continue }
      $eol = if ($t.Contains("`r`n")) { "`r`n" } else { "`n" }
      $ls = $t.Replace("`r`n", "`n").Split("`n"); $drop = @{}; $own = $false; $exl = $null
      # Tables: the example row (every cell is a {...}) goes when the same table has another row.
      $i = 0
      while ($i -lt $ls.Length) {
        if ($ls[$i] -notmatch '^\s*\|') { $i++; continue }
        $a = $i; while ($i -lt $ls.Length -and $ls[$i] -match '^\s*\|') { $i++ }
        $rows = @(); for ($k = $a + 1; $k -lt $i; $k++) { if ($ls[$k] -notmatch '^\s*\|[\s:|-]+\|?\s*$') { $rows += $k } }
        $ex = @($rows | Where-Object { $ours.ContainsKey("home_base\$pg|$(Get-NvPrint $ls[$_])") })
        if ($ex.Count -and $rows.Count -gt $ex.Count) { foreach ($k in $ex) { $drop[$k] = 1 } }
      }
      # The plan's Always list: its example line, once there is a rule of the owner's.
      if ($pg -eq 'PLAN.md') {
        $a = -1; for ($k = 0; $k -lt $ls.Length; $k++) { if ($ls[$k] -match '^## Always') { $a = $k } elseif ($a -ge 0 -and $ls[$k] -match '^## ') { break } elseif ($a -ge 0 -and $ls[$k] -match '^\s*[-*] ') { if ($ours.ContainsKey("home_base\$pg|$(Get-NvPrint $ls[$k])")) { $exl = $k } else { $own = $true } } }
        if ($own -and $null -ne $exl) { $drop[$exl] = 1 }
      }
      # Entries: "## {DATE TIME}: {...}" down to the next heading or line, when another entry is real.
      $heads = @(for ($k = 0; $k -lt $ls.Length; $k++) { if ($ls[$k] -match '^## ') { $k } })
      $real = @($heads | Where-Object { $ls[$_] -match '^## \d{4}-\d\d-\d\d' })
      if ($real.Count) { foreach ($h in $heads) { if ($ours.ContainsKey("home_base\$pg|$(Get-NvPrint $ls[$h])")) { for ($k = $h; $k -lt $ls.Length; $k++) { if ($ls[$k].Trim() -and -not $ours.ContainsKey("home_base\$pg|$(Get-NvPrint $ls[$k])") -and $ls[$k] -ne 'Times: 1') { break }; if ($k -gt $h -and $ls[$k] -match '^#{1,3} ') { break }; $drop[$k] = 1 } } } }
      if (-not $drop.Count) { continue }
      $keep = @(for ($k = 0; $k -lt $ls.Length; $k++) { if (-not $drop.ContainsKey($k)) { $ls[$k] } })
      if (-not (Test-NvFree $f) -or -not (Save-NvCopy $base $f)) { continue }
      if ((Read-NvText $f) -cne $t) { continue }
      Set-NvPage $f ($keep -join $eol); $done += $pg
    } catch {}
  }
  return $done
}
