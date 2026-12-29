# Links another AI to a project (12-29). It works by opening the same folder, so this prints the message to paste there. That message makes
# a chat that can't open the folder say NOT LINKED, why and the fix, instead of guessing; one that can says LINKED and the newest note's date.
#   link_ai_v1.ps1 -Project "<folder>" [-For ChatGPT|Gemini|Claude|Other] [-Open]
# -Open (ChatGPT, on this computer): opens the ChatGPT app on the folder with the message typed in. It is never sent: the owner does that.
# It writes nothing. ASCII-only; PowerShell 5.1.
param([Parameter(Mandatory = $true)][string]$Project, [ValidateSet('ChatGPT', 'Gemini', 'Claude', 'Other')][string]$For = 'ChatGPT', [switch]$Open)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'nv_common.ps1')
try { [Console]::OutputEncoding = New-Object Text.UTF8Encoding $false } catch {}
try {
  $Project = [IO.Path]::GetFullPath($Project).TrimEnd('\'); $base = Join-Path $Project 'BotBoard'
  if (-not [IO.File]::Exists((Join-Path $base 'START_PAGE.md'))) { throw "there is no Bot Board in $Project. Set the project up first, or give the project's main folder" }
  if (-not [IO.File]::Exists((Join-Path $Project 'AGENTS.md'))) { throw "AGENTS.md is missing in $Project, and it is what tells another AI to use the Bot Board. Say 'Check my setup' first" }
  # The folder as the owner knows it, without their Windows name in it.
  $show = $Project; $up = [string]$env:USERPROFILE
  if ($up -and $show.StartsWith($up.TrimEnd('\') + '\', [StringComparison]::OrdinalIgnoreCase)) { $show = $show.Substring($up.TrimEnd('\').Length + 1) }
  $fix = switch ($For) {
    'ChatGPT' { "on your computer, open the ChatGPT app (not ChatGPT Classic) and choose Codex. Click Add new project, pick $show, and click Trust folder if it asks." }
    'Gemini' { "on your computer, open the Google Antigravity app. Choose Create New Project, then Add Folder, and pick $show." }
    'Claude' { "on your computer, open the Claude app, go to the Code tab, and pick the folder $show." }
    default { "on your computer, use an app that can open a folder (not a website or a phone app), and open $show in it." }
  }
  $t = (Read-NvText (Join-Path (Split-Path $PSScriptRoot -Parent) 'skills\setup\LINK_AN_AI.md')).Replace("`r`n", "`n").Trim().Replace('{FIX}', $fix)
  Write-Output $t
  if ($Open) {
    Write-Output '---'
    if ($For -ne 'ChatGPT') { Write-Output "NOT OPENED: only the ChatGPT app can be opened from here. Open $show yourself and paste the message."; exit 0 }
    if (-not $env:NERDSVIEW_LINK_TEST -and -not (Test-Path -LiteralPath 'Registry::HKEY_CLASSES_ROOT\codex')) { Write-Output "NOT OPENED: the ChatGPT app with Codex isn't on this computer. Get it from OpenAI's own page, then paste the message."; exit 0 }
    $link = 'codex://new?path=' + [uri]::EscapeDataString($Project); $full = $link + '&prompt=' + [uri]::EscapeDataString($t)
    # Windows drops very long links; then the folder still opens, and the owner pastes the message.
    $typed = $full.Length -le 2000; if ($typed) { $link = $full }
    if ($env:NERDSVIEW_LINK_TEST) { [IO.File]::WriteAllText($env:NERDSVIEW_LINK_TEST, $link) } else { Start-Process $link }
    if ($typed) { Write-Output 'OPENED: the ChatGPT app, on this folder, with the message typed in. Left for the owner: Trust folder if it asks, then send.' }
    else { Write-Output 'OPENED: the ChatGPT app, on this folder. Left for the owner: Trust folder if it asks, then paste the message and send.' }
  }
} catch { Write-Output "PROBLEM: $($_.Exception.Message)"; exit 1 }
exit 0
