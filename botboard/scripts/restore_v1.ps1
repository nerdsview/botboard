# BotBoard: get files back out of a backup, into a new folder (12-28). It never writes into the project itself, and never into a folder that
# already holds something. Big files that an earlier backup holds come from there, by themselves. ASCII-only; PowerShell 5.1.
#   restore_v1.ps1 -Project "<folder>" -List                                 the backups there are, newest first
#   restore_v1.ps1 -Project "<folder>" -To "<new folder>"                    everything, from the newest backup
#   restore_v1.ps1 -Project "<folder>" -To "<new folder>" -Zip "<name>"      from another one (a name from the list, or a full path)
#   ... -File "Drafts\chapter10.txt"                                         only that file (a * stands for anything)
# Every file is checked against the backup's own check number (CRC) as it comes out. One that is damaged, or whose backup is gone, is looked for
# in the other backups: the same file (path, size and time) may be in there whole.
# The project is gone or moved? -Folder "<where the zips are>" instead of -Project.
param([string]$Project = '', [string]$Folder = '', [switch]$List, [string]$Zip = '', [string]$To = '', [string]$File = '')
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'nv_common.ps1')
try { [Console]::OutputEncoding = (New-Object Text.UTF8Encoding $false) } catch {}
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
try {
  $only = '\.zip$'
  if (-not $Folder) {
    if (-not $Project) { throw 'say which project: -Project "<folder>"' }
    $Project = [IO.Path]::GetFullPath($Project); if ($Project.Length -gt 3) { $Project = $Project.TrimEnd('\') }
    $base = Join-Path $Project 'BotBoard'; $name = Split-Path $Project -Leaf; if ($name -match '^[A-Za-z]:\\?$') { $name = 'Drive ' + $name.Substring(0, 1) }
    $Folder = Join-Path ((Get-NvHome).TrimEnd('\') + ' backups') $name; $cfg = Join-Path $base 'nerdsview_settings.json'
    if ([IO.File]::Exists($cfg)) { try { $c = Read-NvText $cfg | ConvertFrom-Json; if ($c.backup_folder) { $Folder = [string]$c.backup_folder } } catch {} }
    $code = [BitConverter]::ToString((New-Object Security.Cryptography.MD5CryptoServiceProvider).ComputeHash([Text.Encoding]::UTF8.GetBytes($Project.ToLowerInvariant()))).Replace('-', '').Substring(0, 6).ToLowerInvariant()
    $only = '^' + [regex]::Escape($name) + '_' + $code + '_\d{4}-\d\d-\d\d_\d{4}\.zip$'
  }
  $moved = $(if ($Project) { ". Was the project's folder renamed or moved? Its older backups are under its old name: run this with -Folder `"<where those zips are>`" instead of -Project" })
  if ($Zip -and [IO.Path]::IsPathRooted($Zip)) { $Folder = Split-Path $Zip -Parent; $Zip = Split-Path $Zip -Leaf; $only = '\.zip$' }
  if (-not [IO.Directory]::Exists($Folder)) { throw "there is no backup folder $Folder$moved" }
  $all = @(Get-ChildItem -LiteralPath $Folder -Filter '*.zip' -File | Where-Object { $_.Name -match $only }); $all = @(Get-NvNewestFirst $all)
  if (-not $all.Count) { throw "there are no backups of this project in $Folder$moved" }
  if ($List) {
    # A backup kept only because a later one needs a file from it can miss big files of its own (audit 12-28). The status knows which need what;
    # else the zip is opened, unless it's kept online only.
    $needs = $null; if ($Project) { try { $needs = (Read-NvText (Join-Path $base 'backup_status.json') | ConvertFrom-Json).needs_of } catch {} }
    "In ${Folder}:"
    foreach ($z in $all) {
      $nd = @(); if ($needs -and $needs.PSObject.Properties[$z.Name]) { $nd = @($needs.($z.Name)) } elseif (-not ([int]$z.Attributes -band 0x401000)) { try { $nd = @((Read-NvBigList $z.FullName) | ForEach-Object { $_.Zip } | Select-Object -Unique) } catch {} }
      $lost = @($nd | Where-Object { $_ -and -not [IO.File]::Exists((Join-Path $Folder $_)) }).Count
      "$($z.Name)  ($('{0:N0}' -f ($z.Length / 1KB)) KB)$(if (Test-NvFuture $z.Name) { '  its date is wrong: the clock was off when it was made' })$(if ($lost) { '  NOT COMPLETE: kept for a later backup; some big files of that day may be gone' })"
    }
    exit 0
  }
  if (-not $To) { throw 'say where to put the files: -To "<a new folder>"' }
  $To = [IO.Path]::GetFullPath($To).TrimEnd('\')
  if ($Project -and -not $File -and (($To + '\').StartsWith($Project.TrimEnd('\') + '\', [StringComparison]::OrdinalIgnoreCase))) { throw "$To is inside the project, so every later backup would hold it all twice: choose a folder outside it" }
  if ([IO.Directory]::Exists($To) -and [IO.Directory]::GetFileSystemEntries($To).Length) { throw "$To already holds something: choose a new folder, so nothing is written over" }
  $pick = if ($Zip) { @($all | Where-Object { $_.Name -ieq $Zip })[0] } else { $all[0] }
  if (-not $pick) { throw "there is no backup $Zip in $Folder" }
  $want = $File.Replace('/', '\').TrimStart('\'); $wild = $want.Replace('`', '``').Replace('[', '`[').Replace(']', '`]'); $n = 0   # only * and ? stand for something
  $bad = New-Object System.Collections.Generic.List[string]
  # .NET doesn't compare the check number when it unpacks, so a damaged photo came out "fine". Compiled, because a script would take minutes.
  $crc = $null; $crcOf = [IO.Compression.ZipArchiveEntry].GetField('_crc32', [Reflection.BindingFlags]'NonPublic,Instance')
  if ($crcOf) { try {
    if (-not ('NvCrc' -as [type])) { Add-Type -TypeDefinition 'public static class NvCrc { static uint[] t = Make(); static uint[] Make() { var a = new uint[256]; for (uint i = 0; i < 256; i++) { uint c = i; for (int k = 0; k < 8; k++) c = (c & 1) != 0 ? 0xEDB88320u ^ (c >> 1) : c >> 1; a[i] = c; } return a; } public static uint Of(string f) { uint c = 0xFFFFFFFFu; var b = new byte[1 << 16]; using (var s = System.IO.File.OpenRead(f)) { int n; while ((n = s.Read(b, 0, b.Length)) > 0) for (int i = 0; i < n; i++) c = t[(c ^ b[i]) & 0xFF] ^ (c >> 8); } return c ^ 0xFFFFFFFFu; } }' }
    $crc = $true
  } catch {} }
  $put = {   # one entry to its place, checked by its size and its check number
    param($e, [string]$rel, [long]$size)
    $d = [IO.Path]::GetFullPath((Join-Path $To $rel)); if (-not $d.StartsWith($To + '\', [StringComparison]::OrdinalIgnoreCase)) { throw "a name that points outside the folder" }
    [void][IO.Directory]::CreateDirectory((Split-Path $d -Parent)); $ok = $false
    try {
      [IO.Compression.ZipFileExtensions]::ExtractToFile($e, $d, $false)
      if ((New-Object IO.FileInfo $d).Length -ne $size) { throw 'it came out with another size' }
      if ($crc -and [NvCrc]::Of($d) -ne [uint32]$crcOf.GetValue($e)) { throw 'it is damaged in the backup' }
      $ok = $true
    } finally { if (-not $ok -and [IO.File]::Exists($d)) { try { [IO.File]::Delete($d) } catch {} } }   # its own half or damaged copy, never the owner's: $To was empty
  }
  # The same big file, whole, from another backup than $not. $true = found and put in place.
  $elsewhere = {
    param($q, [string]$not)
    foreach ($o in $all) {
      if ($o.Name -eq $not -or ([int]$o.Attributes -band 0x401000)) { continue }
      try {
        if (-not @((Read-NvBigList $o.FullName) | Where-Object { $_.Zip -eq $o.Name -and $_.Path -eq $q.Path -and $_.Size -eq $q.Size -and $_.Ticks -eq $q.Ticks }).Count) { continue }
        $z2 = [IO.Compression.ZipFile]::OpenRead($o.FullName)
        try { $e2 = @($z2.Entries | Where-Object { $_.FullName.Replace('/', '\') -eq $q.Path })[0]; if ($e2) { & $put $e2 $q.Path $q.Size; return $true } } finally { $z2.Dispose() }
      } catch {}
    }
    return $false
  }
  $big = Read-NvBigList $pick.FullName; $src = @{ $pick.Name = @('*') }
  $z = [IO.Compression.ZipFile]::OpenRead($pick.FullName)
  try {
    foreach ($e in $z.Entries) {
      $rel = $e.FullName.Replace('/', '\'); if (-not $e.Name -or $rel -eq $NvBigList -or ($want -and $rel -notlike $wild)) { continue }
      try { & $put $e $rel $e.Length; $n++ }
      catch { $why = $_.Exception.Message; $q = @($big | Where-Object { $_.Path -eq $rel })[0]; if ($q -and (& $elsewhere $q $pick.Name)) { $n++ } else { $bad.Add("$rel ($why)") } }
    }
  } finally { $z.Dispose() }
  foreach ($g in ($big | Where-Object { $_.Zip -ne $pick.Name -and (-not $want -or $_.Path -like $wild) } | Group-Object Zip)) {
    try {
      $z = [IO.Compression.ZipFile]::OpenRead((Join-Path $Folder $g.Name))
      try {
        $by = @{}; foreach ($e in $z.Entries) { $by[$e.FullName.Replace('/', '\')] = $e }
        foreach ($q in $g.Group) { try { if (-not $by[$q.Path]) { throw "it isn't in $($g.Name)" }; & $put $by[$q.Path] $q.Path $q.Size; $n++ } catch { $why = $_.Exception.Message; if (& $elsewhere $q $g.Name) { $n++ } else { $bad.Add("$($q.Path) ($why)") } } }
      } finally { $z.Dispose() }
    } catch { foreach ($q in $g.Group) { if (& $elsewhere $q $g.Name) { $n++ } else { $bad.Add("$($q.Path) (the backup that holds it, $($g.Name), is gone or won't open)") } } }
  }
  # Files that were open in another program when this backup was made aren't in it: say so, or nobody would miss them until later.
  $out = @(); $z = [IO.Compression.ZipFile]::OpenRead($pick.FullName)
  try { $e = $z.GetEntry($NvBigList); if ($e) { $r = New-Object IO.StreamReader($e.Open(), [Text.Encoding]::UTF8); try { $out = @($r.ReadToEnd().Replace("`r`n", "`n").Split("`n") | Where-Object { $_.StartsWith("LEFT OUT`t") } | ForEach-Object { $_.Substring(9) } | Where-Object { -not $want -or $_ -like $wild }) } finally { $r.Dispose() } } } finally { $z.Dispose() }
  if ($want -and -not $n -and -not $bad.Count -and -not $out.Count) { "Not in this backup: $want ($($pick.Name)). Try an earlier one: -List shows them."; exit 0 }
  "$n file(s) from $($pick.Name) are in $To. The project's own files were not touched."
  if ($out.Count) { "LEFT OUT WHEN THIS BACKUP WAS MADE: $($out.Count) file(s) were in use then: $((@($out) | Select-Object -First 10) -join '; '). Look for them in the project itself, or in an earlier backup." }
  if ($bad.Count) { "NOT EVERYTHING: $($bad.Count) file(s) could not be brought back: $((@($bad) | Select-Object -First 10) -join '; ')"; exit 1 }
} catch { "PROBLEM: $($_.Exception.Message)"; exit 1 }
exit 0
