# BotBoard: finish an install, or update, in one go (12-29: one real update took six questions and four commands).
#   install_v1.ps1 -Zip "<zip>"   after the zip was unzipped into the add-on folder: puts every file in place, takes away what an older
#                                 version left there, switches the small always-there part on in Claude, and checks the result.
#   install_v1.ps1 -Update        the same, but first gets the newest zip itself, only ever from BotBoard's own download page.
#   install_v1.ps1                the same without a zip: only the Claude part and the check.
# It touches BotBoard's own folder (the "addon" folder this script is in) and Claude's list of add-ons, nothing else: no project, no notes.
# Prints OK or PROBLEM lines for the AI. ASCII-only; PowerShell 5.1.
param([string]$Zip = '', [switch]$Update, [string]$Claude = '')
$ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue'
$utf8 = New-Object Text.UTF8Encoding $false; try { [Console]::OutputEncoding = $utf8 } catch {}
$from = 'https://github.com/nerdsview/botboard/releases/latest/download/BotBoard_addon.zip'
function Get-Json([string]$f) { try { return ([IO.File]::ReadAllText($f, $utf8) | ConvertFrom-Json) } catch { return $null } }
$root = (Get-Item -LiteralPath (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent)).FullName.TrimEnd('\')
$ps = Join-Path $root 'botboard-setup\.claude-plugin\plugin.json'; $was = [string](Get-Json $ps).version; $tmp = ''; $gone = 0; $code = 0
try {
  $git = Test-Path -LiteralPath (Join-Path $root '.git')   # Claude fetched it from GitHub: then Claude keeps the files up to date itself
  if (-not $git -and (Split-Path $root -Leaf) -ne 'addon') { throw "$root is not BotBoard's own 'addon' folder, so nothing was changed. The zip belongs in <Documents>\BotBoard\addon" }
  if (($Update -or $Zip) -and -not $git) {
    $tmp = Join-Path ([IO.Path]::GetTempPath()) ('botboard_' + [Guid]::NewGuid().ToString('N').Substring(0, 8)); [void][IO.Directory]::CreateDirectory($tmp)
    if (-not $Zip) {
      $Zip = Join-Path $tmp 'BotBoard_addon.zip'
      try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12; Invoke-WebRequest -UseBasicParsing $from -OutFile $Zip -TimeoutSec 120 }
      catch { throw "the download didn't work ($($_.Exception.Message)). Nothing was changed. Check the internet connection and try again" }
    }
    if (-not [IO.File]::Exists($Zip)) { throw "there is no zip at $Zip. Nothing was changed" }
    # The whole zip is unpacked and looked at first; only then does anything in the add-on folder change.
    Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
    $new = Join-Path $tmp 'new'; $names = @()
    try {
      $r = [IO.Compression.ZipFile]::OpenRead((Get-Item -LiteralPath $Zip).FullName)
      try {
        foreach ($e in $r.Entries) {
          $n = $e.FullName.Replace('/', '\'); if (-not $e.Name) { continue }
          if ($n -match '(^|\\)\.\.(\\|$)|^\\|:') { throw "odd name in it: $n" }
          $t = Join-Path $new $n; [void][IO.Directory]::CreateDirectory((Split-Path $t -Parent)); [IO.Compression.ZipFileExtensions]::ExtractToFile($e, $t, $true); $names += $n
        }
      } finally { $r.Dispose() }
    } catch { throw "the zip can't be used ($($_.Exception.Message)). Nothing was changed. Download it again" }
    $mj = Get-Json (Join-Path $new '.claude-plugin\marketplace.json'); $nv = [string](Get-Json (Join-Path $new 'botboard-setup\.claude-plugin\plugin.json')).version
    if ($names -notcontains 'INSTALL_FOR_CLAUDE.md' -or [string]$mj.name -ne 'botboard-local' -or -not $nv) { throw 'that zip is not the BotBoard add-on. Nothing was changed' }
    if ($was) { $older = $false; try { $older = ([version]$nv -lt [version]$was) } catch {}; if ($older) { throw "that zip is older ($nv) than the BotBoard that is here ($was). Nothing was changed" } }
    # First see that every file can be replaced, then replace them: never half of the old version and half of the new one (review 12-29).
    # The files that say which version this is go last, so a copy that did stop halfway never looks finished.
    $names = @($names | Where-Object { $_ -notmatch '\.claude-plugin\\' }) + @($names | Where-Object { $_ -match '\.claude-plugin\\' }); $end = (Get-Date).AddSeconds(15)
    foreach ($n in $names) {
      $t = Join-Path $root $n
      while ([IO.File]::Exists($t)) {
        try { $fa = [IO.File]::GetAttributes($t); if ($fa -band [IO.FileAttributes]::ReadOnly) { [IO.File]::SetAttributes($t, ($fa -band (-bnot [IO.FileAttributes]::ReadOnly))) }; ([IO.File]::Open($t, 'Open', 'ReadWrite', 'None')).Dispose(); break }
        catch { if ((Get-Date) -gt $end) { throw "a file is in use ($n). Nothing was changed -> ask the person to close their other Claude chats that use BotBoard, then run this same command again. Don't go on before it says OK" }; Start-Sleep -Milliseconds 700 }
      }
    }
    foreach ($n in $names) { $t = Join-Path $root $n; [void][IO.Directory]::CreateDirectory((Split-Path $t -Parent))
      # In use for a moment (a chat's own step, the search list being made)? Wait for it (12-29: seen in a rehearsal).
      for ($k = 1; $true; $k++) { try { [IO.File]::Copy((Join-Path $new $n), $t, $true); break } catch { if ($k -ge 15) { throw "a file is in use ($n), so this is only HALF DONE -> run this same command again now; it finishes the job. Don't go on before it says OK" }; Start-Sleep -Milliseconds 1000 } }
    }
    # Only leftovers of the kind BotBoard ships, in its own two folders. A file the person put here themselves stays (review 12-29).
    foreach ($f in @(Get-ChildItem -LiteralPath $root -Recurse -File -Force)) { $n = $f.FullName.Substring($root.Length + 1); if ($names -notcontains $n -and $n -match '(?i)^(botboard|botboard-setup)\\.*\.(ps1|md|json|txt)$') { [IO.File]::Delete($f.FullName); $gone++ } }
    foreach ($d in @(Get-ChildItem -LiteralPath $root -Recurse -Directory -Force | Sort-Object { $_.FullName.Length } -Descending)) { if (-not [IO.Directory]::GetFileSystemEntries($d.FullName).Length) { try { [IO.Directory]::Delete($d.FullName) } catch {} } }
  }
  $ver = [string](Get-Json $ps).version; if (-not $ver) { throw "BotBoard's files in $root are not complete. Unzip BotBoard_addon.zip there again" }
  "OK: BotBoard $ver is in place$(if ($was -and $was -ne $ver) { " (it was $was)" })$(if ($gone) { "; $gone file(s) of an older version taken away" })."

  # Claude's own part: the small add-on that is there in every chat.
  $exe = $Claude; if (-not $exe) { $c1 = Get-Command claude -ErrorAction SilentlyContinue | Select-Object -First 1; if ($c1) { $exe = $c1.Source } }
  if ($exe -and $exe -match '\.ps1$' -and (Test-Path -LiteralPath ($exe -replace '\.ps1$', '.cmd'))) { $exe = $exe -replace '\.ps1$', '.cmd' }
  if (-not $exe) {
    # The desktop app's own copy.
    $dirs = foreach ($b in @($env:LOCALAPPDATA, $env:APPDATA) | Where-Object { $_ }) { foreach ($a in @(Get-ChildItem -LiteralPath $b -Directory -Filter 'Claude*' -ErrorAction SilentlyContinue)) { Join-Path $a.FullName 'claude-code'; Get-ChildItem -LiteralPath $a.FullName -Directory -ErrorAction SilentlyContinue | ForEach-Object { Join-Path $_.FullName 'claude-code' } } }
    $exe = @($dirs | Where-Object { Test-Path -LiteralPath $_ } | ForEach-Object { Get-ChildItem -LiteralPath $_ -Recurse -Filter claude.exe -File -ErrorAction SilentlyContinue } | Sort-Object LastWriteTime | Select-Object -Last 1)[0].FullName
  }
  function Ask-Claude { $ErrorActionPreference = 'Continue'; try { return ((& $exe @args 2>&1 | ForEach-Object { "$_" }) -join "`n") } catch { return "$($_.Exception.Message)" } }
  $byHand = "say `"One step needs you. Type these two lines into this chat, one at a time:`" and give them each in its own box: /plugin marketplace add `"$root`" and /plugin install botboard-setup@botboard-local"
  if ($git) { $byHand = "say `"One step needs you. Type these two lines into this chat, one at a time:`" and give them each in its own box: /plugin marketplace update botboard-local and /plugin update botboard-setup@botboard-local" }   # adding this folder by hand would stop its updates
  if (-not $exe) { "PROBLEM: the claude program wasn't found -> $byHand"; $code = 1 }
  else {
    $said = @()
    $ml = Ask-Claude plugin marketplace list
    if ($ml -match '(?m)\bbotboard-local\b') { $said += Ask-Claude plugin marketplace update botboard-local } else { $said += Ask-Claude plugin marketplace add $root }
    $pl = Ask-Claude plugin list
    if ($git) { $v2 = [string](Get-Json $ps).version; if ($v2) { $ver = $v2 } }   # Claude has just fetched the newest files
    $had = $pl -match 'botboard-setup@botboard-local'
    if ($had) { $said += Ask-Claude plugin update botboard-setup@botboard-local } else { $said += Ask-Claude plugin install botboard-setup@botboard-local }
    $pl = Ask-Claude plugin list; $me = [regex]::Match($pl, '(?s)botboard-setup@botboard-local(.*?)(?=\S+@\S+|\z)').Groups[1].Value
    if ($me -match '(?i)disabled') { $said += Ask-Claude plugin enable botboard-setup@botboard-local; $pl = Ask-Claude plugin list; $me = [regex]::Match($pl, '(?s)botboard-setup@botboard-local(.*?)(?=\S+@\S+|\z)').Groups[1].Value }
    if ($me -match [regex]::Escape($ver) -and $me -notmatch '(?i)disabled') { "OK: the part that works in every chat is on ($ver). This was $(if ($had) { 'an update' } else { 'a new install' })." }
    else { "PROBLEM: Claude didn't take the small part ($((($said -join ' / ') -replace '\s+', ' ').Trim())) -> $byHand"; $code = 1 }
  }
} catch { $m1 = $_.Exception.Message; "PROBLEM: $m1$(if ($m1 -notmatch '->') { ' -> say that in plain words' })."; $code = 1 }
finally { if ($tmp -and [IO.Directory]::Exists($tmp)) { try { [IO.Directory]::Delete($tmp, $true) } catch {} } }
exit $code
