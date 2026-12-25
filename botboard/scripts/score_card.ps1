# BotBoard scoring step (chunk 8): scores a job card in PLAN.md by counting only what a reader can count.
#   score_card.ps1 -Plan "<project>\BotBoard\PLAN.md" [-Job "<name>"]      (default: the newest job)
# Sure of the ask (before):    5, minus 1 per unconfirmed Guess or Likely+Big assumption, minus 1 per Done when / Must
#                               line with no number, example or definition.
# Sure of the result (after):  5, minus 1 per not met, not checked, fact from memory, step cut short, own doubt.
# Also flags a brief whose Using line shows no search (it isn't ready). PowerShell 5.1; ASCII-only source.
param([Parameter(Mandatory = $true)][string]$Plan, [string]$Job = '')
$ErrorActionPreference = 'Stop'
$CHECK = [string][char]0x2713; $CROSS = [string][char]0x2717
if (-not (Test-Path -LiteralPath $Plan)) { Write-Output "No plan file at $Plan."; exit 0 }
$lines = [IO.File]::ReadAllLines($Plan, [Text.Encoding]::UTF8)

# Find the job's section: "### Job: <name> ..." up to the next "### " or "## ".
$starts = @(); for ($i = 0; $i -lt $lines.Length; $i++) { if ($lines[$i] -match '^### Job: (.+)$') { $starts += $i } }
if ($starts.Count -eq 0) { Write-Output 'No job card found (a card starts with "### Job: <name>").'; exit 0 }
$s = $starts[-1]
if ($Job) { $m = @($starts | Where-Object { $lines[$_] -like "*$Job*" }); if ($m.Count -eq 0) { Write-Output "No job card named like '$Job'."; exit 0 }; $s = $m[-1] }
$e = $lines.Length; for ($i = $s + 1; $i -lt $lines.Length; $i++) { if ($lines[$i] -match '^#{2,3} ') { $e = $i; break } }
$card = $lines[$s..($e - 1)]

$ask = New-Object System.Collections.Generic.List[string]
$res = New-Object System.Collections.Generic.List[string]
$flags = New-Object System.Collections.Generic.List[string]
$section = ''; $hasUsing = $false; $hasTick = $false
$concrete = '(\d|e\.g\.|for example|example:|means|defined|=|")'

foreach ($l in $card) {
  $t = $l.Trim()
  if ($t -match '^(Serves|Done when|Must|Keeps|Using|Words|Assuming|Tick list|Notes|Scores)\s*:(.*)$') {
    $section = $Matches[1]; $rest = $Matches[2].Trim()
    if ($section -eq 'Using') { $hasUsing = $true; if ($rest -notmatch '(?i)searched:') { $flags.Add('Using line shows no search: the brief is not ready') } }
    if ($section -eq 'Tick list') { $hasTick = $true }
    if (($section -eq 'Done when' -or $section -eq 'Must') -and $rest -and $rest -notmatch $concrete) { $ask.Add("$($section) has no number, example or definition: '$rest'") }
    if ($section -eq 'Notes' -and $rest) { $t = '- ' + $rest } else { continue }
  }
  if ($t -notmatch '^[-*]\s+') { continue }
  $item = $t -replace '^[-*]\s+', ''
  switch ($section) {
    'Must' { if ($item -notmatch $concrete) { $ask.Add("Must has no number, example or definition: '$item'") } }
    'Assuming' {
      # Costs a point: an unconfirmed Guess (any size), or an unconfirmed Likely that would be Big if wrong (D26).
      if ($item -match '(?i)^\[([^\]]*)\]') {
        $tagsIn = $Matches[1]
        $unconf = $tagsIn -match '(?i)\bunconfirmed\b'
        if ($unconf -and (($tagsIn -match '(?i)\bguess\b') -or (($tagsIn -match '(?i)\blikely\b') -and ($tagsIn -match '(?i)\bbig\b')))) {
          $ask.Add("unconfirmed guess: '$($item -replace '^\[[^\]]*\]\s*', '')'")
        }
      }
    }
    'Tick list' {
      if ($item.StartsWith($CROSS) -or $item -match '(?i)^not met\b') { $res.Add("not met: '$($item.TrimStart($CROSS).Trim())'") }
      elseif ($item -match '(?i)^not checked\s*:\s*(.+)$') { $res.Add("could be checked, wasn't: '$($Matches[1])'") }
    }
    'Notes' {
      foreach ($part in ($item -split ';')) {
        $p = $part.Trim()
        if ($p -match '(?i)^from memory\s*:\s*(\S.*)$') { $res.Add("from memory, not a source: '$($Matches[1])'") }
        elseif ($p -match '(?i)^cut short\s*:\s*(\S.*)$') { $res.Add("step cut short: '$($Matches[1])'") }
        elseif ($p -match '(?i)^doubt\s*:\s*(\S.*)$') { $res.Add("own doubt: '$($Matches[1])'") }
      }
    }
  }
}
if (-not $hasUsing) { $flags.Add('no Using line: the brief is not ready') }

$askScore = [math]::Max(0, 5 - $ask.Count)
Write-Output ("Job: {0}" -f ($lines[$s] -replace '^### Job:\s*', ''))
Write-Output ("Sure of the ask: {0}/5{1}" -f $askScore, $(if ($ask.Count) { ' - ' + ($ask -join '; ') } else { '' }))
if ($hasTick) {
  $resScore = [math]::Max(0, 5 - $res.Count)
  Write-Output ("Sure of the result: {0}/5{1}" -f $resScore, $(if ($res.Count) { ' - ' + ($res -join '; ') } else { '' }))
  if ($resScore -lt 4) { Write-Output 'Below 4: offer a second check by a fresh reviewer.' }
} else { Write-Output 'Sure of the result: not scored yet (no tick list).' }
foreach ($f in $flags) { Write-Output "Flag: $f" }
exit 0
