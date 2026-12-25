# BotBoard review packet (chunk 10): everything a fresh reviewer needs, and nothing of the first chat's reasoning.
#   review_packet.ps1 -Project "<folder>" [-Job "<name>"]      (default: the newest job card in PLAN.md)
# Writes BotBoard\reviews\<yyyy-MM-dd>_<job>.md: the reviewer card, the brief (without the maker's tick list,
# notes or scores), and the text of every file the card names (result and sources) that exists and is small.
# Prints the packet path. ASCII-only source; PowerShell 5.1.
param([string]$Project = (Get-Location).Path, [string]$Job = '')
$ErrorActionPreference = 'Stop'
$Project = (Resolve-Path -LiteralPath $Project).Path
$bb = Join-Path $Project 'BotBoard'
$plan = Join-Path $bb 'PLAN.md'
if (-not (Test-Path -LiteralPath $plan)) { Write-Output 'No plan file; write the job card first.'; exit 1 }
$lines = [IO.File]::ReadAllLines($plan, [Text.Encoding]::UTF8)
$starts = @(); for ($i = 0; $i -lt $lines.Length; $i++) { if ($lines[$i] -match '^### Job: ') { $starts += $i } }
if (-not $starts.Count) { Write-Output 'No job card in PLAN.md.'; exit 1 }
$s = $starts[-1]
if ($Job) { $m = @($starts | Where-Object { $lines[$_] -like "*$Job*" }); if (-not $m.Count) { Write-Output "No job card named like '$Job'."; exit 1 }; $s = $m[-1] }
$e = $lines.Length; for ($i = $s + 1; $i -lt $lines.Length; $i++) { if ($lines[$i] -match '^#{2,3} ') { $e = $i; break } }

# The brief: the card up to the maker's own verdicts.
$brief = New-Object System.Collections.Generic.List[string]
foreach ($l in $lines[$s..($e - 1)]) { if ($l -match '^(Tick list|Notes|Scores|Review)\s*:') { break }; $brief.Add($l) }
$jobName = ($lines[$s] -replace '^### Job:\s*', '').Trim()

# Files the card names (backticked, or plain paths with an extension) that exist in the project.
$files = New-Object System.Collections.Generic.List[string]
foreach ($l in $lines[$s..($e - 1)]) {
  foreach ($mm in [regex]::Matches($l, '`([^`]+)`|([\w.\- \\/]+\.(?:md|txt|csv|json|html|tsv|ps1|py|xml|yaml|yml))')) {
    $cand = ($(if ($mm.Groups[1].Success) { $mm.Groups[1].Value } else { $mm.Groups[2].Value })).Trim()
    foreach ($root in @($Project, $bb)) {
      $full = Join-Path $root $cand
      if ((Test-Path -LiteralPath $full -PathType Leaf) -and -not $files.Contains($full)) { $files.Add($full); break }
    }
  }
}

$card = Join-Path $bb 'Helpers\Reviewer.md'
$cardText = if (Test-Path -LiteralPath $card) { [IO.File]::ReadAllText($card, [Text.Encoding]::UTF8) } else { '# Helper: Reviewer' }
$o = New-Object System.Text.StringBuilder
[void]$o.AppendLine("# Review packet: $jobName")
[void]$o.AppendLine('')
[void]$o.AppendLine("You are a fresh reviewer for the project in ``$Project``. You have not seen the chat that did this work, on purpose.")
[void]$o.AppendLine('Check the result against the brief below. Look facts up in the files (below, or in the project folder) instead of trusting them.')
[void]$o.AppendLine('')
[void]$o.AppendLine('Report in this shape, and nothing else:')
[void]$o.AppendLine('- **Met:** <brief lines that are met, with how you checked>')
[void]$o.AppendLine('- **Not met:** <brief lines that are not met, with the evidence>, or "none"')
[void]$o.AppendLine("- **Can't tell:** <lines you could not check, and why>, or ""none""")
[void]$o.AppendLine('- **Unwritten assumptions:** <what this work assumed that the brief does not say>, or "none found"')
[void]$o.AppendLine('- **Sure of the result:** <n>/5 (minus 1 for each not met and each line that could be checked but was not)')
[void]$o.AppendLine('Finding nothing wrong is a valid result. Do not invent problems or rewrite the work.')
[void]$o.AppendLine(''); [void]$o.AppendLine('## Your card'); [void]$o.AppendLine(''); [void]$o.AppendLine($cardText.Trim())
[void]$o.AppendLine(''); [void]$o.AppendLine('## The brief'); [void]$o.AppendLine(''); [void]$o.AppendLine(($brief -join "`n").Trim())
# The plan's Always list, so the reviewer need not open PLAN.md (which holds the maker's own tick lists; bench 4, 12-20).
$aw = New-Object System.Collections.Generic.List[string]; $inA = $false
foreach ($l in $lines) { if ($l -match '^## Always') { $inA = $true; continue }; if ($inA -and $l -match '^## ') { break }; if ($inA) { $aw.Add($l) } }
$awt = ($aw -join "`n").Trim()
if ($awt) { [void]$o.AppendLine(''); [void]$o.AppendLine('## The plan''s Always list (every job follows it)'); [void]$o.AppendLine(''); [void]$o.AppendLine($awt) }
[void]$o.AppendLine(''); [void]$o.AppendLine('Do not open `BotBoard\PLAN.md`: it holds the first chat''s own verdicts. Everything you need from it is above.')
[void]$o.AppendLine(''); [void]$o.AppendLine('## Files the brief names')
foreach ($f in $files) {
  $rel = $f.Substring($Project.Length).TrimStart('\')
  $len = (Get-Item -LiteralPath $f).Length
  [void]$o.AppendLine(''); [void]$o.AppendLine("### $rel")
  if ($len -le 40000) { [void]$o.AppendLine('```'); [void]$o.AppendLine([IO.File]::ReadAllText($f, [Text.Encoding]::UTF8).TrimEnd()); [void]$o.AppendLine('```') }
  else { [void]$o.AppendLine("(too big to paste: $([int]($len / 1KB)) KB; open it in the project folder)") }
}
if (-not $files.Count) { [void]$o.AppendLine(''); [void]$o.AppendLine('(The card names no files that exist. Say so under Can''t tell.)') }

$rd = Join-Path $bb 'reviews'; New-Item -ItemType Directory -Force -Path $rd | Out-Null
$slug = ($jobName -replace '\(.*?\)', '' -replace '[^\w]+', '_').Trim('_'); if ($slug.Length -gt 40) { $slug = $slug.Substring(0, 40) }
$out = Join-Path $rd ("{0}_{1}.md" -f (Get-Date -Format 'yyyy-MM-dd'), $slug)
[IO.File]::WriteAllText($out, $o.ToString(), (New-Object Text.UTF8Encoding $false))
Write-Output $out
exit 0
