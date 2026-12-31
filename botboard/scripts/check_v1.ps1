# BotBoard "Check my setup" (12-25): what works, what doesn't, and the fix. Also when BotBoard isn't on in the folder at all.
#   check_v1.ps1 -Project "<the folder the chat is open in>" [-Online]
# Lines start with OK, FIX (something is wrong; "->" says what to do) or NOTE (good to know). It repairs nothing itself, except that
# it starts a backup check. -Online also asks the public download page which version is newest: only then does it use the internet,
# and it sends nothing about the person or the project. ASCII-only; PowerShell 5.1.
param([string]$Project = (Get-Location).Path, [switch]$Online, [string]$ReleaseUrl = 'https://api.github.com/repos/nerdsview/botboard/releases/latest')
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'nv_common.ps1')
try { [Console]::OutputEncoding = New-Object Text.UTF8Encoding $false } catch {}
$n = @{ OK = 0; FIX = 0; NOTE = 0 }
function Say([string]$k, [string]$t) { $script:n[$k]++; Write-Output ("{0,-4} {1}" -f $k, $t) }
function Read-Json([string]$f) { if (-not (Test-Path -LiteralPath $f)) { return $null }; try { return ([IO.File]::ReadAllText($f, [Text.Encoding]::UTF8) | ConvertFrom-Json) } catch { return $null } }
$turnOn = Join-Path $PSScriptRoot 'turn_on_v1.ps1'
$installLine = 'Install BotBoard: download https://github.com/nerdsview/botboard/releases/latest/download/BotBoard_addon.zip to my Downloads folder, unzip it to Documents\BotBoard\addon, then follow INSTALL_FOR_CLAUDE.md inside it. If this chat can''t save files on my own PC, and can''t start Claude Code there, don''t pretend to do it: tell me this chat can''t install BotBoard, and that I need to open the Claude desktop app on my Windows PC, go to the Code tab, start a chat in my project''s folder and paste this line there.'

# 1. The program itself.
$ver = ''
$pj = Read-Json (Join-Path (Split-Path $PSScriptRoot -Parent) '.claude-plugin\plugin.json'); if ($pj) { $ver = [string]$pj.version }
$need = @('start_v1.ps1', 'listen_v1.ps1', 'guard_v1.ps1', 'backup_v1.ps1', 'save_v2.ps1', 'find_v1.ps1', 'turn_on_v1.ps1')
$gone = @($need | Where-Object { -not (Test-Path -LiteralPath (Join-Path $PSScriptRoot $_)) })
if ($gone.Count) { Say 'FIX' "BotBoard's program is missing files ($($gone -join ', ')) -> paste the install line again: $installLine" }
else { Say 'OK' "BotBoard$(if ($ver) { " $ver" }) is installed." }
$cfgDir = if ($env:CLAUDE_CONFIG_DIR) { $env:CLAUDE_CONFIG_DIR } else { Join-Path $HOME '.claude' }
$us = Read-Json (Join-Path $cfgDir 'settings.json'); $small = $null
if ($us -and $us.enabledPlugins) { foreach ($q in $us.enabledPlugins.PSObject.Properties) { if ($q.Name -like 'botboard-setup@*') { $small = [bool]$q.Value } } }
# Claude keeps its own copy of the small part: an update that skips it leaves an older one there (found 12-25).
$have = ''; $want = ''
$ip = Read-Json (Join-Path $cfgDir 'plugins\installed_plugins.json'); if ($ip -and $ip.plugins) { foreach ($q in $ip.plugins.PSObject.Properties) { if ($q.Name -eq 'botboard-setup@botboard-local') { $have = [string](@($q.Value)[0].version) } } }
$sj = Read-Json (Join-Path (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) 'botboard-setup\.claude-plugin\plugin.json'); if ($sj) { $want = [string]$sj.version }
if ($small -eq $true -and $have -and $want -and $have -ne $want) { Say 'FIX' "The small part that works in every chat is still version $have, not $want -> run: claude plugin marketplace update botboard-local; claude plugin update botboard-setup@botboard-local" }
elseif ($small -eq $true) { Say 'OK' 'Every Claude chat knows "Set up my project" and "Check my setup".' }
else { Say 'FIX' 'New chats may not know "Set up my project" -> run: claude plugin install botboard-setup@botboard-local' }

# 2. This folder.
$full = try { [IO.Path]::GetFullPath($Project).TrimEnd('\') } catch { $Project }
$oldDir = $env:CLAUDE_PROJECT_DIR; $env:CLAUDE_PROJECT_DIR = $null
$root = Find-NvProject $full; $env:CLAUDE_PROJECT_DIR = $oldDir
$list = Join-Path (Get-NvHome) 'projects.txt'; $others = @()
if (Test-Path -LiteralPath $list) { $others = @([IO.File]::ReadAllLines($list, [Text.Encoding]::UTF8) | Where-Object { $_.Trim() }) }
if (-not $root) {
  Say 'FIX' "This folder ($full) has no Bot Board yet, so nothing is remembered here -> offer to set it up now, in this chat."
  $there = @($others | Where-Object { Test-Path -LiteralPath $_ }); if ($there.Count) { Say 'NOTE' "BotBoard is on in: $($there -join '; ')" }
} else {
  $bb = Join-Path $root 'BotBoard'
  Say 'OK' "This project's Bot Board: $bb"
  if ($full -ine $root) { Say 'FIX' "This chat is open in a subfolder, where the safety check and chat saving are off -> open chats in $root" }

  # On, and pointing at a program that is really there?
  $ls = Read-Json (Join-Path $root '.claude\settings.local.json'); $on = $null; $path = ''
  if ($ls) {
    if ($ls.enabledPlugins) { foreach ($q in $ls.enabledPlugins.PSObject.Properties) { if ($q.Name -like 'nerdsview@*') { $on = [bool]$q.Value } } }
    if ($ls.extraKnownMarketplaces) { foreach ($q in $ls.extraKnownMarketplaces.PSObject.Properties) { if ($q.Value.source.path) { $path = [string]$q.Value.source.path } } }
  }
  if ($on -eq $true -and $path -and -not (Test-Path -LiteralPath (Join-Path $path '.claude-plugin\marketplace.json'))) { Say 'FIX' "BotBoard is on here but points at a folder that's gone ($path) -> run: powershell -NoProfile -ExecutionPolicy Bypass -File `"$turnOn`" -Project `"$root`"" }
  elseif ($on -eq $true) { Say 'OK' 'BotBoard is on for this project.' }
  elseif ($on -eq $false) { Say 'NOTE' 'BotBoard was turned off here -> ask before turning it on again.' }
  else { Say 'FIX' "There is a Bot Board, but BotBoard isn't on here -> run: powershell -NoProfile -ExecutionPolicy Bypass -File `"$turnOn`" -Project `"$root`"" }

  # Does a new chat find it?
  $o = ''; try { $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'start_v1.ps1') -Project $root -Check) -join "`n" } catch {}
  # The page itself first: an empty or cut-off one still "loads".
  $sp = Join-Path $bb 'START_PAGE.md'; $st = $null; try { $st = Read-NvText $sp } catch {}
  if ($null -eq $st) { Say 'FIX' 'The start page is locked by another program, so a new chat may not get it -> close whatever has BotBoard\START_PAGE.md open. Nothing is damaged.' }
  elseif ($st.Trim().Length -lt 200 -or $st -notmatch '(?m)^## Always ask first') { Say 'FIX' 'The start page is empty or damaged (its "Always ask first" list is gone) -> "Put it back" can bring back the last good copy.' }
  elseif ($o -match 'BotBoard: loaded') { Say 'OK' 'A new chat here gets the start page, your rules and the last note.' } else { Say 'FIX' "A new chat here would not get the start page, though the page itself is fine -> run the start step and see what it says: powershell -NoProfile -ExecutionPolicy Bypass -File `"$(Join-Path $PSScriptRoot 'start_v1.ps1')`" -Project `"$root`"" }
  foreach ($pq in 'PLAN.md', 'SOURCES.md', 'WAITING.md') { $pp = Join-Path $bb $pq; if (Test-Path -LiteralPath $pp) { try { [void](Read-NvText $pp) } catch { Say 'NOTE' "BotBoard\$pq is locked by another program right now, so chats can't read it. Close it there." } } }
  foreach ($pn in 'AGENTS.md', 'CLAUDE.md') {
    $pf = Join-Path $root $pn
    if (-not (Test-Path -LiteralPath $pf)) { Say 'FIX' "$pn is missing, so other AIs don't know about the Bot Board -> copy it (it's BotBoard's own page, so no need to ask) from: $(Join-Path (Split-Path $PSScriptRoot -Parent) "skills\setup\templates\$pn")" }
    elseif (-not [IO.File]::ReadAllText($pf, [Text.Encoding]::UTF8).Contains('BotBoard')) { Say 'FIX' "$pn doesn't mention the Bot Board -> show it to the owner and offer to add our part at the end." }
  }

  # Backups: made, recent, and it opens.
  $doBk = "powershell -NoProfile -ExecutionPolicy Bypass -File `"$(Join-Path $PSScriptRoot 'backup_v1.ps1')`" -Project `"$root`" -Force"
  $b = Read-Json (Join-Path $bb 'backup_status.json')
  if (-not $b -and (Test-NvLock $bb)) { Say 'NOTE' 'The first backup is being made right now.' }
  elseif (-not $b) { Say 'FIX' "No backup has been made yet -> run: $doBk" }
  elseif (-not $b.ok) { Say 'FIX' "The last backup failed: $($b.message -replace '^PROBLEM: backup failed: ', '') -> fix that, then run: $doBk" }
  else {
    $age = ((Get-Date).Date - ([datetime]$b.when).Date).Days; $zf = [string]$b.file; $opens = $false
    if ($zf -and (Test-Path -LiteralPath $zf)) { try { Add-Type -AssemblyName System.IO.Compression.FileSystem; $z = [IO.Compression.ZipFile]::OpenRead($zf); $opens = ($z.Entries.Count -gt 0); $z.Dispose() } catch {} }
    if (-not $opens) { Say 'FIX' "The newest backup is gone or won't open ($zf); leave it where it is -> run: $doBk" }
    elseif (@(@($b.needs) | Where-Object { $_ -and -not (Test-Path -LiteralPath (Join-Path (Split-Path $zf -Parent) $_)) }).Count) { Say 'FIX' "An older backup that holds big files the newest one leaves out is gone -> run (it puts them in again): $doBk" }
    elseif ($b.partial) { Say 'FIX' "The newest backup is not complete: $($b.skipped) files are missing from it (in use, unreadable, or online-only while offline) -> close other programs, set the folder to `"Always keep on this device`" if it syncs, then run: $doBk" }
    elseif ($age -gt 3) { Say 'NOTE' "The newest backup is $age days old. One is made on each day you use BotBoard here." }
    else { Say 'OK' "Backup: $(if ($age -le 0) { 'today' } elseif ($age -eq 1) { 'yesterday' } else { "$age days ago" }), and it opens. In $(Split-Path $zf -Parent)" }
    if ($b.big) { Say 'NOTE' "Backups are getting big: $($b.big)." }
  }

  # Chats saved, and errors in the last week.
  $sc = Join-Path $bb 'saved_chats'
  $chats = @(Get-ChildItem -LiteralPath $sc -Filter *.jsonl -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending)
  if ($chats.Count) { Say 'OK' "$($chats.Count) chat(s) saved, the newest on $($chats[0].LastWriteTime.ToString('yyyy-MM-dd h:mm tt'))." }
  else { Say 'NOTE' 'No chats saved yet: a chat is saved when it ends, or when the next one starts.' }
  $week = (Get-Date).AddDays(-7).ToString('yyyy-MM-dd')
  foreach ($q in @(@((Join-Path $sc 'save_errors.txt'), '.', 'Saving chats'), @((Join-Path $bb 'guard_log.txt'), 'guard error', 'The safety check'))) {
    if (Test-Path -LiteralPath $q[0]) {
      $er = @([IO.File]::ReadAllLines($q[0]) | Where-Object { $_ -match $q[1] -and $_ -match '^\d{4}-\d\d-\d\d' -and $_.Substring(0, 10) -ge $week })
      if ($er.Count) { $x = $er[-1]; Say 'FIX' "$($q[2]) hit $($er.Count) error(s) this week. The last one: $($x.Substring(0, [Math]::Min(200, $x.Length))) -> look into it." }
    }
  }
  $sync = Get-SyncName $root
  if ($sync) { Say 'NOTE' "This project folder syncs to $sync, and your saved chats with it." }
  $bs2 = if ($b -and $b.file) { Get-SyncName (Split-Path ([string]$b.file) -Parent) } else { '' }
  if ($bs2) { Say 'NOTE' "Your backups sync to $bs2 too, with the saved chats in them (about 12 copies). Rather not? Say where else to keep them." }
}
$lost = @($others | Where-Object { -not (Test-Path -LiteralPath $_) })
if ($lost.Count) { Say 'NOTE' "Projects that were moved, renamed or are on an unplugged drive: $($lost -join '; '). Moved one? Say `"Turn on BotBoard here`" in its new place." }

# 3. A newer version? Only when asked for.
if ($Online) {
  try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    $rq = [Net.HttpWebRequest]::Create($ReleaseUrl); $rq.UserAgent = 'BotBoard'; $rq.Timeout = 8000; $rq.ReadWriteTimeout = 8000
    $rs = $rq.GetResponse(); try { $txt = (New-Object IO.StreamReader($rs.GetResponseStream())).ReadToEnd() } finally { $rs.Dispose() }
    $new = ([string]($txt | ConvertFrom-Json).tag_name).TrimStart('v', 'V')
    if (-not $ver -or -not $new) { throw 'no version found' }
    if ([version]$new -gt [version]$ver) { Say 'NOTE' "BotBoard $new is out; this is $ver. To update, with their yes: powershell -NoProfile -ExecutionPolicy Bypass -File `"$(Join-Path $PSScriptRoot 'install_v1.ps1')`" -Update (or they paste the install line again: $installLine)" } else { Say 'OK' "This is the newest version ($ver)." }
  } catch { Say 'NOTE' "Couldn't check for a newer version ($($_.Exception.Message))." }
}
Write-Output "RESULT: $($n.FIX) to fix, $($n.NOTE) to know, $($n.OK) fine."
exit 0
