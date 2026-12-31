# BotBoard retire step (chunk 11): move something out of the way without losing it or why it went.
#   retire_v1.ps1 -Project "<folder>" -Path "<file, relative to the project>" -Why "<the reason, owner's words>"
#   retire_v1.ps1 -Project "<folder>" -OldNotes 10 -Why "..."   keep the newest 10 catch-up notes, retire the rest
# Retired material goes to BotBoard\archive\<yyyy-MM>\ and gets a row in archive\RETIRED.md. Run only after the
# owner's yes. Nothing is deleted. ASCII-only; PowerShell 5.1.
param([string]$Project = (Get-Location).Path, [string]$Path = '', [int]$OldNotes = 0, [Parameter(Mandatory = $true)][string]$Why)
$ErrorActionPreference = 'Stop'
$Project = (Resolve-Path -LiteralPath $Project).Path
$bb = Join-Path $Project 'BotBoard'
$utf8 = New-Object Text.UTF8Encoding $false
$ad = Join-Path $bb ('archive\' + (Get-Date -Format 'yyyy-MM')); New-Item -ItemType Directory -Force -Path $ad | Out-Null
$log = Join-Path $bb 'archive\RETIRED.md'
if (-not (Test-Path -LiteralPath $log)) { [IO.File]::WriteAllText($log, "# Retired, not lost`n`nEverything here was moved out of the way with the owner's yes. Nothing was deleted.`n`n| Date | What | Was at | Now at | Why |`n|---|---|---|---|---|`n", $utf8) }
$stamp = Get-Date -Format 'yyyy-MM-dd h:mm tt'
$whyCell = $Why -replace '\|', '/'

if ($OldNotes -gt 0) {
  $cu = Join-Path $bb 'CATCH_UP.md'
  $ls = [IO.File]::ReadAllLines($cu, [Text.Encoding]::UTF8)
  $idx = @(); for ($i = 0; $i -lt $ls.Length; $i++) { if ($ls[$i] -match '^## (?!\{)') { $idx += $i } }
  if ($idx.Count -le $OldNotes) { Write-Output "Only $($idx.Count) notes; nothing to retire."; exit 0 }
  $cutAt = $idx[$OldNotes]
  # The retired block runs from the first old note to the template note (if any) or the end.
  $endAt = $ls.Length; for ($i = $cutAt; $i -lt $ls.Length; $i++) { if ($ls[$i] -match '^## \{') { $endAt = $i; break } }
  $moved = $ls[$cutAt..($endAt - 1)]
  $keep = @(); if ($cutAt -gt 0) { $keep += $ls[0..($cutAt - 1)] }; if ($endAt -lt $ls.Length) { $keep += $ls[$endAt..($ls.Length - 1)] }
  $dest = Join-Path $ad ("CATCH_UP_older_{0}.md" -f (Get-Date -Format 'yyyyMMdd_HHmmss'))
  [IO.File]::WriteAllText($dest, "# Older catch-up notes`n`n> Retired $stamp. Why: $Why`n`n" + ($moved -join "`n") + "`n", $utf8)
  [IO.File]::WriteAllText($cu, ($keep -join "`n") + "`n", $utf8)
  $n = @($moved | Where-Object { $_ -match '^## ' }).Count
  [IO.File]::AppendAllText($log, "| $stamp | $n older catch-up notes | BotBoard\CATCH_UP.md | $($dest.Substring($Project.Length + 1)) | $whyCell |`n", $utf8)
  Write-Output "Retired $n notes to $dest"; exit 0
}

$src = if ([IO.Path]::IsPathRooted($Path)) { [IO.Path]::GetFullPath($Path) } else { [IO.Path]::GetFullPath((Join-Path $Project $Path)) }
if (-not (Test-Path -LiteralPath $src)) { Write-Output "Not found: $Path"; exit 1 }
if (-not $src.StartsWith($Project.TrimEnd('\') + '\', [StringComparison]::OrdinalIgnoreCase)) { Write-Output "Not in this project: $Path"; exit 1 }
$Path = $src.Substring($Project.TrimEnd('\').Length + 1)
$dest = Join-Path $ad (Split-Path $src -Leaf)
if (Test-Path -LiteralPath $dest) { $dest = Join-Path $ad ("{0}__{1}{2}" -f [IO.Path]::GetFileNameWithoutExtension($src), (Get-Date -Format 'HHmmss'), [IO.Path]::GetExtension($src)) }
Move-Item -LiteralPath $src -Destination $dest
# Text notes inside the Bot Board also carry the reason at the top; the owner's own files are moved untouched.
if ($src.StartsWith($bb, [StringComparison]::OrdinalIgnoreCase) -and $dest -match '\.(md|txt)$') {
  $t = [IO.File]::ReadAllText($dest, [Text.Encoding]::UTF8)
  [IO.File]::WriteAllText($dest, "> Retired $stamp from $Path. Why: $Why`n`n" + $t, $utf8)
}
[IO.File]::AppendAllText($log, "| $stamp | $(Split-Path $src -Leaf) | $Path | $($dest.Substring($Project.Length + 1)) | $whyCell |`n", $utf8)
try { . (Join-Path $PSScriptRoot 'nv_common.ps1'); [void](Test-KeptPages $bb -Keep) } catch {}   # with the owner's yes: not "gone"
Write-Output "Retired $Path to $dest"
exit 0
