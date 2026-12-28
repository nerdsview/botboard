# BotBoard backup, version 1 (chunk 4; audit fixes 12-21; daily since 12-25). Runs in the background: at the first chat or
# message of a new day, and just before a long chat is condensed (at most every 30 minutes).
# Zips the project folder (leaving out BotBoard\copies), then OPENS the zip to check it, and records the result.
#  - Room first: it measures the project and the drive. Too little room -> no backup, and a plain message.
#  - The zip is written as "<name>.partial" and gets its real name only after it opened fine. A failed one is removed.
#  - Two projects with the same folder name: each zip's name carries a short code made from the project's full path, and
#    old backups are removed by that code, so one project can never remove the other's.
#  - Keeps the newest 3 of this project, the FIRST one of each of the newest 7 days, and the first one of each of the newest
#    5 weeks: about 12 in all. The first, not the last: it still holds what someone loses later that day. "backup_keep" = N
#    in nerdsview_settings.json keeps N: the newest, then the first one of each day before it. Older ones go only after the
#    new one checked fine (D40, D58). The last complete one always stays. Touches nothing else.
#  - Many files left out (in use, or online-only while offline): it says so, and nothing older is removed.
#  - A big file (5 MB and up) that hasn't changed since a kept backup that really holds it stays out of the new zip: a list inside the zip
#    says which backup it is in, and that backup is kept as long as a kept one needs it. After 30 days it goes in again, so no file hangs
#    on one old zip. Both are read and compared first, so a file that changed without a new date, or a damaged backup, is never relied on.
#    -Full puts everything in one zip. restore_v1.ps1 brings all of it back (12-28).
#  - Nothing changed since the last one, and it's still there: no new zip, and the status says so.
param([Parameter(Mandatory = $true)][string]$Project, [switch]$Force, [long]$PretendFree = -1,   # -PretendFree: for tests
      [string]$Why = '', [int]$MinGapMinutes = 0, [switch]$IfChanged, [switch]$Full, [double]$BigMB = 5)   # -IfChanged (a chat ended): also when none is due, but only if something changed
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'nv_common.ps1')
try { [Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'BelowNormal' } catch {}   # never slow the owner's work
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
$utf8 = New-Object Text.UTF8Encoding $false
try { $Project = [IO.Path]::GetFullPath($Project); if ($Project.Length -gt 3) { $Project = $Project.TrimEnd('\') } } catch {}
$base = Join-Path $Project 'BotBoard'
$statusFile = Join-Path $base 'backup_status.json'
$lock = Join-Path $base 'backup_running.txt'
$myLock = $false; $partial = $null; $last = $null; $dest = $null
$needMap = @{}   # for each backup, the earlier ones that hold its big files
function Save-Status($h) { [IO.File]::WriteAllText($statusFile, ($h | ConvertTo-Json -Depth 4), $utf8) }
# Which of this project's zips stay. $list: newest first.
function Get-Stay($list, [int]$keep, [string]$full) {
  $stay = New-Object System.Collections.Generic.HashSet[string]; $firstOf = [ordered]@{}; $weekOf = [ordered]@{}
  foreach ($o in $list) {   # newest first, so the last one written per day (or week) is its first one
    if ($o.Name -notmatch '_(\d{4}-\d\d-\d\d)_\d{4}\.zip$') { [void]$stay.Add($o.Name); continue }
    try { $d = [datetime]::ParseExact($Matches[1], 'yyyy-MM-dd', $null) } catch { [void]$stay.Add($o.Name); continue }
    $firstOf[$d.ToString('yyyyMMdd')] = $o.Name; $weekOf[$d.AddDays(-(([int]$d.DayOfWeek + 6) % 7)).ToString('yyyyMMdd')] = $o.Name   # that week's Monday
  }
  $names = @($list | ForEach-Object { $_.Name })
  if ($keep -ge 1) { foreach ($q in (@($names | Select-Object -First 1) + @($firstOf.Values) + $names)) { if ($stay.Count -lt $keep) { [void]$stay.Add($q) } } }
  else { foreach ($q in (@($names | Select-Object -First 3) + @($firstOf.Values | Select-Object -First 7) + @($weekOf.Values | Select-Object -First 5))) { [void]$stay.Add($q) } }
  if ($full) { [void]$stay.Add((Split-Path $full -Leaf)) }   # the last complete one
  # And the ones that hold a big file a kept one leaves out. What each one needs is remembered in the status, so old zips aren't opened
  # again (one that lives only in OneDrive would be downloaded for it). Can't be read just now? Then nothing goes this time.
  foreach ($q in @($stay)) {
    $o = @($list | Where-Object { $_.Name -eq $q })[0]; if (-not $o) { continue }
    if (-not $needMap.ContainsKey($q)) {
      try { $needMap[$q] = @((Read-NvBigList $o.FullName) | ForEach-Object { $_.Zip } | Where-Object { $_ -ne $q } | Select-Object -Unique) }
      catch [IO.InvalidDataException] { $needMap[$q] = @() }   # a damaged zip: it needs nothing any more
      catch { if ($_.Exception.InnerException -is [IO.InvalidDataException]) { $needMap[$q] = @() } else { foreach ($o2 in $list) { [void]$stay.Add($o2.Name) }; break } }
    }
    foreach ($b in @($needMap[$q])) { if ($b) { [void]$stay.Add([string]$b) } }
  }
  return ,$stay
}
# What the kept ones need, for the status file.
function Get-NeedsOf($list, $stay) { $h = [ordered]@{}; foreach ($o in $list) { if ($stay.Contains($o.Name) -and $needMap.ContainsKey($o.Name)) { $h[$o.Name] = @($needMap[$o.Name]) } }; return $h }
function Size([double]$n) { if ($n -ge 1GB) { return ('{0:0.0} GB' -f ($n / 1GB)) } elseif ($n -ge 1MB) { return ('{0:0} MB' -f ($n / 1MB)) } else { return ('{0:0} KB' -f [Math]::Max(1, $n / 1KB)) } }

try {
  if (-not (Test-Path -LiteralPath (Join-Path $base 'START_PAGE.md'))) { exit 0 }
  if (Test-Path -LiteralPath $statusFile) { try { $last = Get-Content -LiteralPath $statusFile -Raw -Encoding UTF8 | ConvertFrom-Json } catch {} }
  if ($last -and $last.needs_of) { foreach ($q in $last.needs_of.PSObject.Properties) { $needMap[$q.Name] = @($q.Value) } }
  if (-not $Force -and -not $IfChanged -and $last -and $last.ok -and $last.when -and -not (Test-BackupDue $base)) { exit 0 }
  if ($IfChanged -and $last -and -not $last.ok -and -not (Test-BackupDue $base)) { exit 0 }   # a failed one is tried again once a day
  if ($MinGapMinutes -gt 0 -and $last -and $last.ok -and $last.when -and ((Get-Date) - [datetime]$last.when).TotalMinutes -lt $MinGapMinutes) { exit 0 }
  # If the result can't be written down, don't start: every message would make another full backup (review 12-25).
  if (Test-Path -LiteralPath $statusFile) {
    try { if ((Get-Item -LiteralPath $statusFile).IsReadOnly) { (Get-Item -LiteralPath $statusFile).IsReadOnly = $false }; $sf = [IO.File]::Open($statusFile, 'Open', 'ReadWrite', 'ReadWrite'); $sf.Dispose() }
    catch { Write-Output "No backup made: $statusFile can't be written ($($_.Exception.Message))"; exit 0 }
  }
  # One at a time. The lock is made in one step, so two chats starting together can't both get it. It names this
  # process, so one left behind by a power cut doesn't count.
  if ((Test-Path -LiteralPath $lock) -and -not (Test-NvLock $base)) { Remove-Item -LiteralPath $lock -ErrorAction SilentlyContinue }
  try {
    $lf = [IO.File]::Open($lock, 'CreateNew', 'Write', 'Read'); $myLock = $true
    try { $lb = $utf8.GetBytes("$(Get-Date -Format 's')|$PID"); $lf.Write($lb, 0, $lb.Length) } finally { $lf.Dispose() }
  } catch { if (Test-Path -LiteralPath $lock) { Write-Output 'No new backup: another one of this project is running right now.'; exit 0 } else { throw } }   # another one is running

  $name = Split-Path $Project -Leaf
  if ($name -match '^[A-Za-z]:\\?$') { $name = 'Drive ' + $name.Substring(0, 1) }   # a project that is a whole drive
  $md5 = New-Object Security.Cryptography.MD5CryptoServiceProvider
  $code = [BitConverter]::ToString($md5.ComputeHash($utf8.GetBytes($Project.ToLowerInvariant()))).Replace('-', '').Substring(0, 6).ToLowerInvariant()
  $dest = Join-Path ((Get-NvHome).TrimEnd('\') + ' backups') $name   # Documents\BotBoard backups, beside Documents\BotBoard
  $keep = 0   # 0 = the days-and-weeks plan above
  $cfg = Join-Path $base 'nerdsview_settings.json'
  if (Test-Path -LiteralPath $cfg) { try { $c = Get-Content -LiteralPath $cfg -Raw -Encoding UTF8 | ConvertFrom-Json; if ($c.backup_folder) { $dest = [string]$c.backup_folder }; if ([int]$c.backup_keep -ge 1) { $keep = [int]$c.backup_keep } } catch {} }
  if (([IO.Path]::GetFullPath($dest).TrimEnd('\') + '\').StartsWith($Project.TrimEnd('\') + '\', [StringComparison]::OrdinalIgnoreCase)) {
    throw "the backup folder is inside the project, so each backup would hold the last ones: choose another place"
  }
  New-Item -ItemType Directory -Force -Path $dest | Out-Null
  $mineRx = '^' + [regex]::Escape($name) + '_' + $code + '_\d{4}-\d\d-\d\d_\d{4}\.zip'
  # Left over from a backup that was cut off (the computer went off): this project's own unfinished files.
  Get-ChildItem -LiteralPath $dest -Filter '*.partial' -File | Where-Object { $_.Name -match ($mineRx + '\.partial$') } | ForEach-Object { try { Remove-Item -LiteralPath $_.FullName } catch {} }
  # Two in the same minute: the second takes the next one, so it never replaces a zip that another one may need, and the newest one always
  # has the latest name (cleaning up goes by the names).
  $at = Get-Date
  $lastAt = @(Get-ChildItem -LiteralPath $dest -Filter '*.zip' -File | Where-Object { $_.Name -match ($mineRx + '$') } | Sort-Object Name | Select-Object -Last 1 | ForEach-Object { [datetime]::ParseExact($_.Name.Substring($_.Name.Length - 19, 15), 'yyyy-MM-dd_HHmm', $null) })
  if ($lastAt.Count -and $lastAt[0] -ge $at.AddMinutes(-1) -and $lastAt[0] -lt $at.AddMinutes(10)) { $n1 = $lastAt[0].AddMinutes(1); if ($n1.ToString('yyyyMMddHHmm') -gt $at.ToString('yyyyMMddHHmm')) { $at = $n1 } }
  do { $zipPath = Join-Path $dest ("{0}_{1}_{2}.zip" -f $name, $code, $at.ToString('yyyy-MM-dd_HHmm')); $at = $at.AddMinutes(1) } while ([IO.File]::Exists($zipPath))

  # What goes in, and how big it is.
  $root = $Project.TrimEnd('\') + '\'
  $skip = (Join-Path $base 'copies').TrimEnd('\') + '\'
  $added = 0; $skipped = 0; $bytes = [long]0
  $listErr = @()
  $files = @(Get-ChildItem -LiteralPath $Project -Recurse -File -Force -ErrorAction SilentlyContinue -ErrorVariable listErr |
    Where-Object { -not $_.FullName.StartsWith($skip, [StringComparison]::OrdinalIgnoreCase) -and $_.FullName -ine $lock -and $_.FullName -ine ($root + $NvBigList) })   # that list comes along when a backup was unzipped as the project
  $skipped += @($listErr).Count   # an unreadable or over-long path is left out, not a failed backup (review finding 12)
  # What BotBoard rewrites by itself doesn't count as a change.
  $selfRx = '^BotBoard\\(INDEX\.md|saved_chats\\INDEX\.md|(backup|tidy|week)_status\.json|guard_log\.txt|backup_running\.txt|tools\\.*)$'
  # One fingerprint of every other file's name, size and time: a rename or an older file put back counts as a change too.
  $marks = New-Object System.Collections.Generic.List[string]
  foreach ($f in $files) {
    $bytes += $f.Length
    $rel = $f.FullName.Substring($root.Length); if ($rel -match $selfRx) { continue }
    $marks.Add("$rel|$($f.Length)|$($f.LastWriteTimeUtc.Ticks)")
  }
  $marks.Sort([StringComparer]::Ordinal)
  $sha = [Security.Cryptography.SHA256]::Create()   # in pieces, so a folder with very many files needs little memory
  foreach ($m in $marks) { $mb = [Text.Encoding]::UTF8.GetBytes($m + "`n"); [void]$sha.TransformBlock($mb, 0, $mb.Length, $null, 0) }
  [void]$sha.TransformFinalBlock((New-Object byte[] 0), 0, 0); $sig = [BitConverter]::ToString($sha.Hash).Replace('-', '').ToLowerInvariant()
  $needGone = @(@($last.needs) | Where-Object { $_ -and -not [IO.File]::Exists((Join-Path $dest $_)) }).Count
  if (-not $Force -and $last -and $last.ok -and $last.file -and $last.sig -eq $sig -and -not $last.skipped -and -not $needGone -and
      [IO.File]::Exists([string]$last.file) -and (Get-Item -LiteralPath $last.file).Length -eq $last.zip_bytes) {
    $h = [ordered]@{}; foreach ($q in $last.PSObject.Properties) { $h[$q.Name] = $q.Value }
    $h.when = Get-Date -Format 's'; $h.message = "fine: nothing changed since the last one ($((Get-Item -LiteralPath $last.file).LastWriteTime.ToString('yyyy-MM-dd h:mm tt'))), so it still holds everything"
    Save-Status $h; exit 0
  }

  # Big files that are safe in an earlier backup already: same path, size and time, that backup is there and under 30 days old, and what it
  # holds is the same as the file, byte for byte (review 12-28: a file still open in another program keeps its old date, and an old zip can
  # get damaged). What is kept online only isn't downloaded for this: it was opened and checked when it was made. Mail, database and disk
  # files always go in.
  $bigMin = [long]($BigMB * 1MB); $had = @{}; $holds = @{}; $where = @{}; $wasBig = @{}; $hurt = @{}; $hash = New-Object Security.Cryptography.SHA256CryptoServiceProvider
  if (-not $Full) {
    $prev = if ($last -and $last.last_full) { [string]$last.last_full } elseif ($last -and $last.file) { [string]$last.file } else { '' }
    try { if ($prev -and (Split-Path $prev -Parent) -ieq $dest) { foreach ($q in (Read-NvBigList $prev)) { $had["$($q.Path)|$($q.Size)|$($q.Ticks)"] = $q.Zip; $wasBig[$q.Path] = 1 } } } catch { $had = @{} }
    foreach ($zn in @($had.Values | Select-Object -Unique)) {
      $holds[$zn] = @{}
      if ($zn -notmatch ($mineRx + '$') -or $zn -notmatch '_(\d{4}-\d\d-\d\d)_\d{4}\.zip$' -or ((Get-Date) - [datetime]$Matches[1]).TotalDays -gt 30 -or (Test-NvFuture $zn)) { continue }
      # Kept online only: taken at its word (it was opened and checked when it was made) instead of downloaded.
      $hf = New-Object IO.FileInfo (Join-Path $dest $zn); if (-not $hf.Exists) { continue }
      if ([int]$hf.Attributes -band 0x401000) { foreach ($q in $had.Keys) { if ($had[$q] -eq $zn) { $holds[$zn][$q.Split('|')[0]] = $true } }; continue }
      try {
        $hz = [IO.Compression.ZipFile]::OpenRead($hf.FullName)
        try {
          $in = @{}; foreach ($e in $hz.Entries) { if ($e.Length -ge $bigMin) { $in[$e.FullName.Replace('/', '\')] = $e } }
          foreach ($q in $had.Keys) {
            if ($had[$q] -ne $zn) { continue }
            $c3 = $q.Split('|'); $fi = New-Object IO.FileInfo ($root + $c3[0])
            if (-not $in[$c3[0]] -or -not $fi.Exists -or $fi.Length -ne [long]$c3[1] -or $fi.LastWriteTimeUtc.Ticks -ne [long]$c3[2] -or $in[$c3[0]].Length -ne $fi.Length) { continue }
            if ([int]$fi.Attributes -band 0x401000) { $holds[$zn][$c3[0]] = $true; continue }
            $h1 = ''; $h2 = ''
            try { $s1 = [IO.File]::Open($fi.FullName, 'Open', 'Read', 'ReadWrite,Delete'); try { $h1 = [BitConverter]::ToString($hash.ComputeHash($s1)) } finally { $s1.Dispose() } } catch { continue }
            try { $s2 = $in[$c3[0]].Open(); try { $h2 = [BitConverter]::ToString($hash.ComputeHash($s2)) } finally { $s2.Dispose() } } catch { $hurt[$zn] = 1 }
            if ($h1 -and $h1 -eq $h2) { $holds[$zn][$c3[0]] = $true }
          }
        } finally { $hz.Dispose() }
      } catch { $holds[$zn] = @{}; $hurt[$zn] = 1 }
    }
  }
  $bytesIn = [long]0; $newBig = [long]0
  foreach ($f in $files) {
    if ($f.Length -ge $bigMin) {
      $rel = $f.FullName.Substring($root.Length); $always = ($f.Extension -match '(?i)^\.(pst|ost|accdb|mdb|db|db3|sqlite\d?|hc|tc|vhdx?|vmdk|qbw)$'); $zn = $had["$rel|$($f.Length)|$($f.LastWriteTimeUtc.Ticks)"]
      if ($zn -and $holds[$zn][$rel] -and -not $always) { $where[$rel] = $zn; continue }
      if (-not $wasBig[$rel] -and -not $always) { $newBig += $f.Length }
    }
    $bytesIn += $f.Length
  }

  # Room: the worst case is a zip as big as the files (photos and video don't shrink), and the drive keeps 2 GB free.
  # The last backup's own size is a better guess when there is one.
  $free = $PretendFree
  if ($free -lt 0) { try { $free = (New-Object IO.DriveInfo ([IO.Path]::GetPathRoot([IO.Path]::GetFullPath($dest)))).AvailableFreeSpace } catch { $free = -1 } }   # a network folder: can't tell
  $need = $bytesIn; $lastIn = if ($last.bytes_in) { $last.bytes_in } else { $last.bytes }
  if ($last -and $lastIn -and $last.zip_bytes) { $need = [Math]::Min($bytesIn, [long]($last.zip_bytes * 1.2 + [Math]::Max(0, $bytesIn - $lastIn))) }
  $lastFull = if ($last -and $last.last_full) { [string]$last.last_full } elseif ($last -and $last.ok -and $last.file) { [string]$last.file } elseif ($last -and $last.last_good) { [string]$last.last_good } else { '' }
  if ($free -ge 0 -and $free -lt $need + 2GB -and $keep -ge 1) {
    # The owner asked for fewer: make room by dropping the extra ones first. The newest and the last complete one stay.
    $old = @(Get-ChildItem -LiteralPath $dest -Filter '*.zip' -File | Where-Object { $_.Name -match ($mineRx + '$') }); $old = @(Get-NvNewestFirst $old)
    $st = Get-Stay $old ([Math]::Max(1, $keep - 1)) $lastFull
    foreach ($o in $old) { if (-not $st.Contains($o.Name)) { $len = $o.Length; try { Remove-Item -LiteralPath $o.FullName; $free += $len } catch {} } }
  }
  if ($free -ge 0 -and $free -lt $need + 2GB) {
    throw "not enough room. This backup may need $(Size $need), and the drive has $(Size $free) free (2 GB is kept free). Clear some space, choose another backup place, or keep fewer backups"
  }

  $partial = $zipPath + '.partial'
  if ([IO.File]::Exists($partial)) { [IO.File]::Delete($partial) }
  $zip = [IO.Compression.ZipFile]::Open($partial, 'Create')
  $leftOut = New-Object System.Collections.Generic.List[string]   # by name, so a restore from this zip can say so
  $first = New-Object byte[] 65536; $rows = New-Object System.Collections.Generic.List[string]; $zipName = Split-Path $zipPath -Leaf
  try {
    foreach ($f in $files) {
      $rel = $f.FullName.Substring($root.Length)
      if ($where[$rel]) { $rows.Add("$rel`t$($f.Length)`t$($f.LastWriteTimeUtc.Ticks)`t$($where[$rel])"); continue }
      $fs = $null
      try { $fs = [IO.File]::Open($f.FullName, 'Open', 'Read', 'ReadWrite,Delete'); $n1 = $fs.Read($first, 0, $first.Length) }
      catch { if ($fs) { $fs.Dispose() }; $skipped++; $leftOut.Add($rel); continue }   # in use, unreadable, or an online-only file while offline
      try {
        # A write that fails (a full drive) must fail the backup, not count as one file left out.
        $e = $zip.CreateEntry($rel.Replace('\', '/'), [IO.Compression.CompressionLevel]::Optimal)
        try { $e.LastWriteTime = New-Object DateTimeOffset $f.LastWriteTime } catch {}
        $es = $e.Open(); try { $es.Write($first, 0, $n1); $fs.CopyTo($es) } finally { $es.Dispose() }
        $added++
        if ($f.Length -ge $bigMin) { $rows.Add("$rel`t$($f.Length)`t$($f.LastWriteTimeUtc.Ticks)`t$zipName") }
      } finally { $fs.Dispose() }
    }
    if ($rows.Count -or $leftOut.Count) {
      $e = $zip.CreateEntry($NvBigList, [IO.Compression.CompressionLevel]::Optimal); $sw = New-Object IO.StreamWriter($e.Open(), $utf8)
      try {
        $sw.Write("Big files in this backup$(if ($where.Count) { `": $($where.Count) of them haven't changed, so they are in an earlier backup, not in this zip`" }).`r`nTo get everything back, ask for `"Put it back`" in a chat, or copy each file below from the zip named at the end of its line. Those zips are in the same folder; keep them.`r`n`r`nfile`tsize`ttime`tthe zip that holds it`r`n")
        $sw.Write(($rows -join "`r`n") + "`r`n")
        if ($leftOut.Count) { $sw.Write("`r`nLeft out of this backup, because they were in use or couldn't be read:`r`n" + ((@($leftOut) | Select-Object -First 500 | ForEach-Object { "LEFT OUT`t$_" }) -join "`r`n") + "`r`n") }
      } finally { $sw.Dispose() }
    }
  } finally { $zip.Dispose() }

  # Test-open: count the entries and read every one to the end.
  $read = 0
  $z = [IO.Compression.ZipFile]::OpenRead($partial)
  try {
    $buf = New-Object byte[] 65536
    foreach ($e in $z.Entries) { $s = $e.Open(); try { while ($s.Read($buf, 0, $buf.Length) -gt 0) {} } finally { $s.Dispose() }; if ($e.FullName -ne $NvBigList) { $read++ } }
  } finally { $z.Dispose() }
  if (($added -eq 0 -and -not $where.Count) -or $read -ne $added) { throw "it wrote $added files but could read back $read" }

  [IO.File]::Move($partial, $zipPath)   # this never stops to ask, as Move-Item can
  $partial = $null
  $zipBytes = (Get-Item -LiteralPath $zipPath).Length
  $msg = "fine: $added files, opened and checked"
  $needs = @($where.Values | Select-Object -Unique | Sort-Object)
  if ($where.Count) { $msg += "; $($where.Count) big file(s) that didn't change are in $(if ($needs.Count -eq 1) { "the backup of $(([regex]::Match($needs[0], '_(\d{4}-\d\d-\d\d)_\d{4}\.zip$')).Groups[1].Value)" } else { "$($needs.Count) earlier backups" })" }
  foreach ($q in $hurt.Keys) { $msg += "; the backup $q is damaged, so the big files it held went in again" }
  # Many left out = not a full copy: say so first, and remove nothing older because of it.
  $short = ($skipped -ge 10 -or ($skipped -ge 3 -and $skipped -gt 0.05 * ($added + $skipped)))
  if ($short) { $msg = "NOT COMPLETE: $skipped of $($added + $skipped) files were in use, unreadable or online-only and are not in it" }
  elseif ($skipped -gt 0) { $msg += "; $skipped file(s) were in use or unreadable and left out" }
  if (-not $short) { $lastFull = $zipPath }
  $needMap[$zipName] = $needs
  # Keep the newest ones of THIS project; never anything else.
  $mine = @(Get-ChildItem -LiteralPath $dest -Filter '*.zip' -File | Where-Object { $_.Name -match ($mineRx + '$') }); $mine = @(Get-NvNewestFirst $mine)
  $stay = Get-Stay $mine $keep $lastFull
  if ($short -and $mine.Count -le 30) { foreach ($o in $mine) { [void]$stay.Add($o.Name) } }
  $gone = 0; $kept = [long]0; $nKept = 0
  foreach ($o in $mine) { if ($stay.Contains($o.Name)) { $kept += $o.Length; $nKept++ } else { try { $len = $o.Length; Remove-Item -LiteralPath $o.FullName; $gone++ } catch { $kept += $len; $nKept++ } } }
  $plan = if ($keep -ge 1) { "keeping $keep" } else { 'keeping one a day for a week and one a week for a month' }
  if ($gone) { $msg += "; $gone older backup(s) removed ($plan)" }
  # Say so early when they will add up: over 10 GB, or more than the free room.
  $slots = if ($keep -ge 1) { $keep } else { 12 }
  $inAll = [long]($zipBytes + [Math]::Max(0, $zipBytes - $newBig) * ($slots - 1)); $big = $null   # new big files go in once
  if ($free -ge 0 -and $nKept -lt $slots -and ($inAll - $kept) -gt ($free - 2GB)) { $big = "one backup is $(Size $zipBytes); $slots of them won't fit on this drive" }
  elseif ($inAll -gt 10GB) { $big = "one backup is $(Size $zipBytes), so $slots of them take about $(Size $inAll)" }
  if ($big) { $msg += "; BIG: $big" }
  Save-Status ([ordered]@{ when = (Get-Date -Format 's'); ok = $true; partial = [bool]$short; file = $zipPath; last_full = $lastFull; files = $added; skipped = $skipped; bytes = $bytes; bytes_in = $bytesIn; zip_bytes = $zipBytes; big_elsewhere = $where.Count; needs = $needs; needs_of = (Get-NeedsOf $mine $stay); kept = $nKept; kept_bytes = $kept; sig = $sig; why = $Why; big = $big; message = $msg })
}
catch {
  $why = $_.Exception.Message
  if ($partial -and [IO.File]::Exists($partial)) { try { [IO.File]::Delete($partial) } catch { $why += " (an unfinished file is left at $partial)" } }
  $h = [ordered]@{ when = (Get-Date -Format 's'); ok = $false; file = $null; files = 0; skipped = 0; message = "PROBLEM: backup failed: $why" }
  # The last good one still counts: say where it is.
  $lg = if ($last -and $last.ok -and $last.file) { [string]$last.file } elseif ($last -and $last.last_good) { [string]$last.last_good } else { $null }
  if ($lg -and (Test-Path -LiteralPath $lg)) {
    $h.last_good = $lg; $h.message += ". The last good backup is from $((Get-Item -LiteralPath $lg).LastWriteTime.ToString('yyyy-MM-dd'))"
    if ($last.bytes) { $h.bytes = $last.bytes; $h.bytes_in = $last.bytes_in; $h.zip_bytes = $last.zip_bytes; $h.needs = $last.needs }
    if ($last.needs_of) { $h.needs_of = $last.needs_of }
  }
  if ($last -and $last.last_full) { $h.last_full = $last.last_full }
  Save-Status $h
}
finally {
  if ($myLock) { Remove-Item -LiteralPath $lock -ErrorAction SilentlyContinue }   # only its own lock
}
exit 0
