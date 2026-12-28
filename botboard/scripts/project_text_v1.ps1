# BotBoard's instructions for a Claude Project (12-27). A Project's online chats never see BotBoard; they only get the Project's own
# instructions, so this writes those: BotBoard\PROJECT_TEXT.md, from the template, with this project's folder filled in.
#   project_text_v1.ps1 -Project "<folder>" [-Real "one real chapter, read by one real reader"] [-Again]
# It prints the text to hand over. A page that is already there is kept as it is, unless -Again (a copy of the old one is kept).
# ASCII-only; PowerShell 5.1.
param([Parameter(Mandatory = $true)][string]$Project, [string]$Real = '', [switch]$Again)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'nv_common.ps1')
$utf8 = New-Object Text.UTF8Encoding $false
try { [Console]::OutputEncoding = $utf8 } catch {}
try {
  $Project = [IO.Path]::GetFullPath($Project).TrimEnd('\'); $base = Join-Path $Project 'BotBoard'
  if (-not [IO.File]::Exists((Join-Path $base 'START_PAGE.md'))) { throw "there is no Bot Board in $Project" }
  $to = Join-Path $base 'PROJECT_TEXT.md'
  if (-not [IO.File]::Exists($to) -or $Again) {
    $t = Read-NvText (Join-Path (Split-Path $PSScriptRoot -Parent) 'skills\setup\templates\PROJECT_TEXT.md')
    # The folder as the owner knows it: "OneDrive\Desktop\Garden", not the whole path with their Windows name in it.
    $show = $Project; $up = [string]$env:USERPROFILE
    if ($up -and $show.StartsWith($up.TrimEnd('\') + '\', [StringComparison]::OrdinalIgnoreCase)) { $show = $show.Substring($up.TrimEnd('\').Length + 1) }
    if (-not $Real) { $Real = 'one real customer, page, photo or measurement, whichever fits, next to what we expected' }
    $t = $t.Replace('{PROJECT_FOLDER}', $show).Replace('{REAL_THING}', $Real.Trim().TrimEnd('.'))
    if ([IO.File]::Exists($to)) { Save-NvCopy $base $to | Out-Null }
    [IO.File]::WriteAllText($to, $t, $utf8)
  }
  Write-Output (Read-NvText $to)
} catch { Write-Output "PROBLEM: $($_.Exception.Message)"; exit 1 }
exit 0
