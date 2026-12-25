# BotBoard weekly backup, version 1 (chunk 4; audit fixes 12-21). Run in the background by the start step when due.
# Zips the project folder (leaving out BotBoard\copies), then OPENS the zip to check it, and records the result.
#  - Room first: it measures the project and the drive. Too little room -> no backup, and a plain message.
#  - The zip is written as "<name>.partial" and gets its real name only after it opened fine. A failed one is removed.
#  - Two projects with the same folder name: each zip's name carries a short code made from the project's full path, and
#    old backups are removed by that code, so one project can never remove the other's.
#  - Keeps the newest 8 of this project ("backup_keep" in nerdsview_settings.json: another number) and removes older ones
#    only after the new one checked fine (D40). Touches nothing else.
param([Parameter(Mandatory = $true)][string]$Project, [switch]$Force, [long]$PretendFree = -1)   # -PretendFree: for tests
$ErrorActionPreference = 'Stop'
try { [Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'BelowNormal' } catch {}   # never slow the owner's work
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
$utf8 = New-Object Text.UTF8Encoding $false
try { $Project = [IO.Path]::GetFullPath($Project); if ($Project.Length -gt 3) { $Project = $Project.TrimEnd('\') } } catch {}
$base = Join-Path $Project 'BotBoard'
$statusFile = Join-Path $base 'backup_status.json'
$lock = Join-Path $base 'backup_running.txt'
$myLock = $false; $partial = $null; $last = $null; $dest = $null
function Save-Status($h) { [IO.File]::WriteAllText($statusFile, ($h | ConvertTo-Json -Depth 4), $utf8) }
function Size([double]$n) { if ($n -ge 1GB) { return ('{0:0.0} GB' -f ($n / 1GB)) } elseif ($n -ge 1MB) { return ('{0:0} MB' -f ($n / 1MB)) } else { return ('{0:0} KB' -f [Math]::Max(1, $n / 1KB)) } }

try {
  if (-not (Test-Path -LiteralPath (Join-Path $base 'START_PAGE.md'))) { exit 0 }
  if (Test-Path -LiteralPath $statusFile) { try { $last = Get-Content -LiteralPath $statusFile -Raw -Encoding UTF8 | ConvertFrom-Json } catch {} }
  if (-not $Force -and $last -and $last.ok -and $last.when) {
    if (((Get-Date) - [datetime]$last.when).TotalDays -lt 7) { exit 0 }
  }
  # One at a time. The lock is made in one step, so two chats starting together can't both get it.
  if ((Test-Path -LiteralPath $lock) -and ((Get-Date) - (Get-Item -LiteralPath $lock).LastWriteTime).TotalHours -ge 6) { Remove-Item -LiteralPath $lock -ErrorAction SilentlyContinue }
  try {
    $lf = [IO.File]::Open($lock, 'CreateNew', 'Write', 'Read'); $myLock = $true
    try { $lb = $utf8.GetBytes((Get-Date -Format 's')); $lf.Write($lb, 0, $lb.Length) } finally { $lf.Dispose() }
  } catch { if (Test-Path -LiteralPath $lock) { exit 0 } else { throw } }   # another one is running

  $name = Split-Path $Project -Leaf
  if ($name -match '^[A-Za-z]:\\?$') { $name = 'Drive ' + $name.Substring(0, 1) }   # a project that is a whole drive
  $md5 = New-Object Security.Cryptography.MD5CryptoServiceProvider
  $code = [BitConverter]::ToString($md5.ComputeHash($utf8.GetBytes($Project.ToLowerInvariant()))).Replace('-', '').Substring(0, 6).ToLowerInvariant()
  $dest = Join-Path ([Environment]::GetFolderPath('MyDocuments')) ("BotBoard backups\" + $name)
  $keep = 8
  $cfg = Join-Path $base 'nerdsview_settings.json'
  if (Test-Path -LiteralPath $cfg) { try { $c = Get-Content -LiteralPath $cfg -Raw -Encoding UTF8 | ConvertFrom-Json; if ($c.backup_folder) { $dest = [string]$c.backup_folder }; if ([int]$c.backup_keep -ge 1) { $keep = [int]$c.backup_keep } } catch {} }
  if (([IO.Path]::GetFullPath($dest).TrimEnd('\') + '\').StartsWith($Project.TrimEnd('\') + '\', [StringComparison]::OrdinalIgnoreCase)) {
    throw "the backup folder is inside the project, so each backup would hold the last ones: choose another place"
  }
  New-Item -ItemType Directory -Force -Path $dest | Out-Null
  $mineRx = '^' + [regex]::Escape($name) + '_' + $code + '_\d{4}-\d\d-\d\d_\d{4}\.zip'
  # Left over from a backup that was cut off (the computer went off): this project's own unfinished files.
  Get-ChildItem -LiteralPath $dest -Filter '*.partial' -File | Where-Object { $_.Name -match ($mineRx + '\.partial$') } | ForEach-Object { try { Remove-Item -LiteralPath $_.FullName } catch {} }
  $zipPath = Join-Path $dest ("{0}_{1}_{2}.zip" -f $name, $code, (Get-Date -Format 'yyyy-MM-dd_HHmm'))

  # What goes in, and how big it is.
  $root = $Project.TrimEnd('\') + '\'
  $skip = (Join-Path $base 'copies').TrimEnd('\') + '\'
  $added = 0; $skipped = 0; $bytes = [long]0
  $listErr = @()
  $files = @(Get-ChildItem -LiteralPath $Project -Recurse -File -Force -ErrorAction SilentlyContinue -ErrorVariable listErr |
    Where-Object { -not $_.FullName.StartsWith($skip, [StringComparison]::OrdinalIgnoreCase) -and $_.FullName -ine $lock })
  $skipped += @($listErr).Count   # an unreadable or over-long path is left out, not a failed backup (review finding 12)
  foreach ($f in $files) { $bytes += $f.Length }

  # Room: the worst case is a zip as big as the files (photos and video don't shrink), and the drive keeps 2 GB free.
  # The last backup's own size is a better guess when there is one.
  $free = $PretendFree
  if ($free -lt 0) { try { $free = (New-Object IO.DriveInfo ([IO.Path]::GetPathRoot([IO.Path]::GetFullPath($dest)))).AvailableFreeSpace } catch { $free = -1 } }   # a network folder: can't tell
  $need = $bytes
  if ($last -and $last.bytes -and $last.zip_bytes) { $need = [Math]::Min($bytes, [long]($last.zip_bytes * 1.2 + [Math]::Max(0, $bytes - $last.bytes))) }
  if ($free -ge 0 -and $free -lt $need + 2GB) {
    throw "not enough room. This backup may need $(Size $need), and the drive has $(Size $free) free (2 GB is kept free). Clear some space, choose another backup place, or keep fewer backups"
  }

  $partial = $zipPath + '.partial'
  if ([IO.File]::Exists($partial)) { [IO.File]::Delete($partial) }
  $zip = [IO.Compression.ZipFile]::Open($partial, 'Create')
  $first = New-Object byte[] 65536
  try {
    foreach ($f in $files) {
      $rel = $f.FullName.Substring($root.Length)
      $fs = $null
      try { $fs = [IO.File]::Open($f.FullName, 'Open', 'Read', 'ReadWrite,Delete'); $n1 = $fs.Read($first, 0, $first.Length) }
      catch { if ($fs) { $fs.Dispose() }; $skipped++; continue }   # in use, unreadable, or an online-only file while offline
      try {
        # A write that fails (a full drive) must fail the backup, not count as one file left out.
        $e = $zip.CreateEntry($rel, [IO.Compression.CompressionLevel]::Optimal)
        try { $e.LastWriteTime = New-Object DateTimeOffset $f.LastWriteTime } catch {}
        $es = $e.Open(); try { $es.Write($first, 0, $n1); $fs.CopyTo($es) } finally { $es.Dispose() }
        $added++
      } finally { $fs.Dispose() }
    }
  } finally { $zip.Dispose() }

  # Test-open: count the entries and read every one to the end.
  $read = 0
  $z = [IO.Compression.ZipFile]::OpenRead($partial)
  try {
    $buf = New-Object byte[] 65536
    foreach ($e in $z.Entries) { $s = $e.Open(); try { while ($s.Read($buf, 0, $buf.Length) -gt 0) {} } finally { $s.Dispose() }; $read++ }
  } finally { $z.Dispose() }
  if ($added -eq 0 -or $read -ne $added) { throw "it wrote $added files but could read back $read" }

  if ([IO.File]::Exists($zipPath)) { [IO.File]::Delete($zipPath) }   # a second one in the same minute
  [IO.File]::Move($partial, $zipPath)   # these never stop to ask, as Remove-Item can
  $partial = $null
  $zipBytes = (Get-Item -LiteralPath $zipPath).Length
  $msg = "fine: $added files, opened and checked"
  if ($skipped -gt 0) { $msg += "; $skipped file(s) were in use or unreadable and left out" }
  # Keep the newest ones of THIS project; never anything else.
  $mine = @(Get-ChildItem -LiteralPath $dest -Filter '*.zip' -File | Where-Object { $_.Name -match ($mineRx + '$') } | Sort-Object Name -Descending)
  $gone = 0
  foreach ($o in ($mine | Select-Object -Skip $keep)) { try { Remove-Item -LiteralPath $o.FullName; $gone++ } catch {} }
  if ($gone) { $msg += "; $gone older backup(s) removed (keeping the newest $keep)" }
  $kept = [long]0; foreach ($o in ($mine | Select-Object -First $keep)) { $kept += $o.Length }
  # Say so early when they will add up: over 10 GB, or over a quarter of the free room.
  $full = [long]($zipBytes * $keep); $big = $null
  if ($free -ge 0 -and $mine.Count -lt $keep -and ($full - $kept) -gt ($free - 2GB)) { $big = "one backup is $(Size $zipBytes); $keep of them won't fit on this drive" }
  elseif ($full -gt 10GB) { $big = "one backup is $(Size $zipBytes), so $keep of them take about $(Size $full)" }
  if ($big) { $msg += "; BIG: $big" }
  Save-Status ([ordered]@{ when = (Get-Date -Format 's'); ok = $true; file = $zipPath; files = $added; skipped = $skipped; bytes = $bytes; zip_bytes = $zipBytes; kept = [Math]::Min($mine.Count, $keep); kept_bytes = $kept; big = $big; message = $msg })
}
catch {
  $why = $_.Exception.Message
  if ($partial -and [IO.File]::Exists($partial)) { try { [IO.File]::Delete($partial) } catch { $why += " (an unfinished file is left at $partial)" } }
  $h = [ordered]@{ when = (Get-Date -Format 's'); ok = $false; file = $null; files = 0; skipped = 0; message = "PROBLEM: backup failed: $why" }
  # The last good one still counts: say where it is.
  $lg = if ($last -and $last.ok -and $last.file) { [string]$last.file } elseif ($last -and $last.last_good) { [string]$last.last_good } else { $null }
  if ($lg -and (Test-Path -LiteralPath $lg)) {
    $h.last_good = $lg; $h.message += ". The last good backup is from $((Get-Item -LiteralPath $lg).LastWriteTime.ToString('yyyy-MM-dd'))"
    if ($last.bytes) { $h.bytes = $last.bytes; $h.zip_bytes = $last.zip_bytes }
  }
  Save-Status $h
}
finally {
  if ($myLock) { Remove-Item -LiteralPath $lock -ErrorAction SilentlyContinue }   # only its own lock
}
exit 0
