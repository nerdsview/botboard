# BotBoard on/off switch, version 1 (audit item 11, 12-21). The add-on is switched on for one project at a time, so
# chats in every other folder run at full speed: each add-on step costs about a second.
#   turn_on_v1.ps1 -Project "<folder>"          on for this project (safe to repeat; also after moving to another computer)
#   turn_on_v1.ps1 -Project "<folder>" -Off     off for this project. The Bot Board folder and everything in it stay.
#   turn_on_v1.ps1 -Project "<folder>" -Off -Pages   also moves our AGENTS.md and CLAUDE.md out of the project folder, into
#                                               BotBoard\off\ (they tell every AI to use the Bot Board). On again puts them back.
#   turn_on_v1.ps1 -Project "<folder>" -Separate   on, even though a folder above it has a Bot Board of its own
#   turn_on_v1.ps1 -List                        the projects it is on for
# It changes one file, <project>\.claude\settings.local.json (the project's own, this computer only), keeps everything
# else in it, and keeps a copy of how it was. PowerShell 5.1; ASCII-only.
param([string]$Project, [switch]$Off, [switch]$Pages, [switch]$List, [switch]$Separate)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'nv_common.ps1')
$utf8 = New-Object Text.UTF8Encoding $false
try { [Console]::OutputEncoding = $utf8 } catch {}   # folder names with accents came out broken (review 12-24)
$ours = [ordered]@{ 'AGENTS.md' = "# BotBoard: this project's Bot Board"; 'CLAUDE.md' = '# BotBoard (by NerdsView)' }   # how our pages start
$nvHome = Get-NvHome
$listFile = Join-Path $nvHome 'projects.txt'
function Read-List { if (Test-Path -LiteralPath $listFile) { return @([IO.File]::ReadAllLines($listFile, [Text.Encoding]::UTF8) | Where-Object { $_.Trim() }) } else { return @() } }
function Set-Prop($o, [string]$n, $v) { if ($o.PSObject.Properties[$n]) { $o.$n = $v } else { $o | Add-Member -NotePropertyName $n -NotePropertyValue $v } }

if ($List) { $l = @(Read-List | ForEach-Object { if ([IO.Directory]::Exists($_)) { $_ } else { "$_  (not there now: moved, renamed, or on another drive)" } }); if ($l.Count) { $l } else { 'BotBoard is not on for any project yet.' }; exit 0 }
try {
  if (-not $Project) { throw 'say which folder: -Project "<folder>"' }
  if (-not (Test-Path -LiteralPath $Project -PathType Container)) { throw "there is no folder $Project" }
  $Project = (Get-Item -LiteralPath $Project -Force).FullName
  if ($Project.Length -gt 3) { $Project = $Project.TrimEnd('\') }

  # A folder inside a project that already has a Bot Board: a second one there would split the notes in two (audit 12-28).
  $hasBoard = Test-Path -LiteralPath (Join-Path $Project 'BotBoard\START_PAGE.md')
  if (-not $Off -and -not $Separate -and -not $hasBoard) {
    $up = Split-Path $Project -Parent
    while ($up) {
      if (Test-Path -LiteralPath (Join-Path $up 'BotBoard\START_PAGE.md')) { throw "this folder is inside $up, which already has a Bot Board. Open the chat in $up instead. (A separate project after all? Run this again with -Separate.)" }
      $up = Split-Path $up -Parent
    }
  }

  # Where the add-on is: the folder with the marketplace file, above this script, or the installed place.
  $addon = $null
  foreach ($c in @((Split-Path (Split-Path $PSScriptRoot -Parent) -Parent), (Join-Path $nvHome 'addon'))) {
    if (-not $addon -and (Test-Path -LiteralPath (Join-Path $c '.claude-plugin\marketplace.json'))) { $addon = $c }
  }
  if (-not $addon) { throw "the add-on's folder isn't there ($(Join-Path $nvHome 'addon')); install BotBoard again" }
  $market = [string]((Get-Content -LiteralPath (Join-Path $addon '.claude-plugin\marketplace.json') -Raw -Encoding UTF8 | ConvertFrom-Json).name)
  $id = "nerdsview@$market"
  # A copy Claude fetched from GitHub itself (it holds .git) is already known to Claude by its web address. Writing its folder
  # here would replace that address and stop its updates (seen 12-23), so then only the on switch is written.
  $fetched = Test-Path -LiteralPath (Join-Path $addon '.git')

  $dir = Join-Path $Project '.claude'; $file = Join-Path $dir 'settings.local.json'
  $s = New-Object PSObject; $before = ''
  if (Test-Path -LiteralPath $file) {
    $before = [IO.File]::ReadAllText($file, [Text.Encoding]::UTF8)
    if ($before.Trim()) { try { $s = $before | ConvertFrom-Json } catch { throw "this project's settings file can't be read, so nothing was changed: $file" } }
    if (-not ($s -is [Management.Automation.PSCustomObject])) { throw "this project's settings file isn't what I expect, so nothing was changed: $file" }
  } elseif ($Off -and -not $Pages) { "BotBoard was not on for $Project."; exit 0 }

  if (-not $s.enabledPlugins) { Set-Prop $s 'enabledPlugins' (New-Object PSObject) }
  Set-Prop $s.enabledPlugins $id (-not $Off)
  if (-not $s.extraKnownMarketplaces) { Set-Prop $s 'extraKnownMarketplaces' (New-Object PSObject) }
  if ($Off -or $fetched) { $s.extraKnownMarketplaces.PSObject.Properties.Remove($market) }
  else { Set-Prop $s.extraKnownMarketplaces $market ([pscustomobject]@{ source = [pscustomobject]@{ source = 'directory'; path = $addon } }) }
  $after = $s | ConvertTo-Json -Depth 50
  if ($after -ne $before) {
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    if ($before) { [IO.File]::WriteAllText("$file.before_botboard", $before, $utf8) }
    [IO.File]::WriteAllText($file, $after, $utf8)
  }
  $chk = [IO.File]::ReadAllText($file, [Text.Encoding]::UTF8) | ConvertFrom-Json
  if ([bool]$chk.enabledPlugins.$id -eq [bool]$Off) { throw "the change didn't stick in $file" }

  # The list of projects, for updates and for removing the add-on.
  New-Item -ItemType Directory -Force -Path $nvHome | Out-Null
  $l = @(Read-List | Where-Object { $_ -ine $Project }); if (-not $Off) { $l += $Project }
  [IO.File]::WriteAllText($listFile, $(if ($l.Count) { ($l -join "`r`n") + "`r`n" } else { '' }), $utf8)

  # The two pages in the project folder that send every AI to the Bot Board.
  $offDir = Join-Path $Project 'BotBoard\off'; $still = @(); $mixed = @()
  foreach ($pn in $ours.Keys) {
    $pf = Join-Path $Project $pn; $pk = Join-Path $offDir $pn
    if (-not $Off) { if ((Test-Path -LiteralPath $pk) -and -not (Test-Path -LiteralPath $pf)) { Move-Item -LiteralPath $pk -Destination $pf; "Put back $pn." }; continue }
    if (-not (Test-Path -LiteralPath $pf)) { continue }
    $pt = [IO.File]::ReadAllText($pf, [Text.Encoding]::UTF8)
    if (-not $pt.Contains($ours[$pn])) { continue }
    if (-not $pt.TrimStart().StartsWith($ours[$pn])) { $mixed += $pn; continue }   # the owner's own page with ours added
    if (-not $Pages) { $still += $pn; continue }
    New-Item -ItemType Directory -Force -Path $offDir | Out-Null
    if (Test-Path -LiteralPath $pk) { Move-Item -LiteralPath $pk -Destination ("$pk.{0}" -f (Get-Date -Format 'yyyyMMddHHmmss')) }
    Move-Item -LiteralPath $pf -Destination $pk; "Moved $pn to BotBoard\off."
  }
  if ($still) { "STILL THERE: $($still -join ' and ') in the project folder. They tell every AI to use the Bot Board. Offer to take them out; with a yes, run this again with -Off -Pages." }
  if ($mixed) { "STILL THERE: a BotBoard part in the owner's own $($mixed -join ' and '). Offer to take out only that part (from '# BotBoard' on), by hand." }
  if ($Off) { "BotBoard is off for $Project, from the next chat there. Its Bot Board folder and files are still there." }
  else {
    "BotBoard is on for $Project, from the next chat opened in that folder."
    # Its own Bot Board is there already (turned on again, or the project was moved): setting it up again would copy blank pages over the notes.
    $half = $false; if ($hasBoard) { try { $half = (Read-NvText (Join-Path $Project 'BotBoard\START_PAGE.md')).Contains('{PURPOSE_ONE_SENTENCE}') } catch {} }
    if ($hasBoard -and -not $half) { "ALREADY SET UP: this folder has a Bot Board with notes in it. Don't run setup and never copy pages over it. Tell the owner to open a new chat in this folder." }
    elseif ($half) { "SETUP STOPPED HALFWAY here. Don't copy the pages again: go on from BotBoard\setup_progress.md, with $(Join-Path (Split-Path $PSScriptRoot -Parent) 'skills\setup\SKILL.md')" }
    else { "Setup steps to follow now: $(Join-Path (Split-Path $PSScriptRoot -Parent) 'skills\setup\SKILL.md')" }
  }
} catch { "PROBLEM: $($_.Exception.Message)"; exit 1 }
exit 0
