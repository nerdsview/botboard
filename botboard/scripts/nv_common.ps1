# NerdsView shared helpers (dot-source this file). PowerShell 5.1 only.

function Get-NvHome {
  if ($env:NERDSVIEW_HOME) { return $env:NERDSVIEW_HOME }
  return (Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'BotBoard')
}

# The project folder a chat belongs to: the nearest folder, going up, that holds BotBoard\START_PAGE.md. A chat's
# working folder moves when it changes folder, so looking only there switched every step off in a subfolder
# (audit 12-21). The folder the chat was opened in goes first, then the folder it is in now. $null = no Bot Board.
function Find-NvProject([string]$from) {
  foreach ($start in @($env:CLAUDE_PROJECT_DIR, $from)) {
    if (-not $start) { continue }
    try { $d = [IO.Path]::GetFullPath($start.Replace('/', '\')) } catch { continue }
    while ($d) {
      if ([IO.File]::Exists([IO.Path]::Combine($d, 'BotBoard\START_PAGE.md'))) { if ($d.Length -gt 3) { $d = $d.TrimEnd('\') }; return $d }
      $d = [IO.Path]::GetDirectoryName($d)
    }
  }
  return $null
}

# Where the start step leaves a new chat's first line for the before-message step, which hands it over beside the owner's
# first message (audit item 12: from the start note alone, 2 of 11 test chats opened with it). $null = no usable id.
function Get-FirstLineFile([string]$session) {
  $id = $session -replace '[^A-Za-z0-9-]', ''
  if (-not $id) { return $null }
  return (Join-Path ([IO.Path]::GetTempPath()) "botboard_first_$id.txt")
}

# The project's tag list: the "**Tags:** a, b, c." line on the start page.
function Get-TagList([string]$base) {
  $sp = Join-Path $base 'START_PAGE.md'
  if (-not (Test-Path -LiteralPath $sp)) { return @() }
  foreach ($l in [IO.File]::ReadAllLines($sp, [Text.Encoding]::UTF8)) {
    if ($l -match '^\*\*Tags:\*\*\s*(.+)$') {
      $s = $Matches[1]
      $cut = $s.IndexOf('. '); if ($cut -ge 0) { $s = $s.Substring(0, $cut) }
      return @($s.TrimEnd('.') -split ',' | ForEach-Object { $_.Trim().ToLowerInvariant() } | Where-Object { $_ -and $_ -notmatch '[{}]' })
    }
  }
  return @()
}

# The owner's rules: what stands under "## Always" in PLAN.md, without the template's own words.
function Get-RuleList([string]$plan) {
  $out = @(); $in = $false
  if (-not (Test-Path -LiteralPath $plan)) { return ,$out }
  foreach ($l in [IO.File]::ReadAllLines($plan, [Text.Encoding]::UTF8)) {
    if ($l -match '^## ') { $in = ($l -match '^## Always'); continue }
    if (-not $in -or $l -match '\{[^}]*\}') { continue }
    $t = ($l -replace '^\s*Every job follows these\.\s*', '' -replace "^\s*The owner's rules, in their words\..*$", '').Trim()
    if ($t -and $t -ne '---') { if ($t -notmatch '^[-*|]') { $t = "- $t" }; $out += $t }
  }
  return ,$out
}

# Lessons, one line each, oldest first. Chats write them as "## <date>: <lesson>" or as rows of a table.
function Get-LessonList([string]$file) {
  $out = @(); $col = 1
  if (-not (Test-Path -LiteralPath $file)) { return $out }
  foreach ($l in [IO.File]::ReadAllLines($file, [Text.Encoding]::UTF8)) {
    $t = ''
    if ($l -match '^## (?!\{)(.+)$') { $t = $Matches[1] -replace '^\d{4}-\d\d-\d\d[^:]{0,12}:\s*', '' }
    elseif ($l -match '^\|\s*\d{4}-\d\d-\d\d') { $c = @($l.Trim().Trim('|') -split '\|'); if ($c.Count -gt $col) { $t = $c[$col] } }
    elseif ($l -match '^\|') { $h = @($l.Trim().Trim('|') -split '\|' | ForEach-Object { $_.Trim() }); for ($i = 0; $i -lt $h.Count; $i++) { if ($h[$i] -match '(?i)lesson') { $col = $i } } }
    $t = $t.Trim()
    if ($t -and $t -notmatch '(?i)withdrawn') { if ($t.Length -gt 160) { $t = $t.Substring(0, 157) + '...' }; $out += "- $t" }
  }
  return $out
}

# Automatic tags: the project tags a text mentions most (at least $min times), top $max. Marked "auto" by callers.
function Get-AutoTags([string]$text, [string[]]$tags, [int]$max = 3, [int]$min = 2) {
  $scores = @()
  foreach ($t in $tags) {
    $stem = $t
    foreach ($suf in @('ing', 'ed', 'es', 's')) { if ($stem.Length -gt ($suf.Length + 3) -and $stem.EndsWith($suf)) { $stem = $stem.Substring(0, $stem.Length - $suf.Length); break } }
    $rx = '(?<![\p{L}\p{N}])' + [regex]::Escape($stem).Replace('\ ', '[\s-]') + '[\p{L}]*'
    $n = [regex]::Matches($text, $rx, 'IgnoreCase').Count
    if ($n -ge $min) { $scores += [pscustomobject]@{ T = $t; N = $n } }
  }
  return @($scores | Sort-Object -Property N -Descending | Select-Object -First $max | ForEach-Object { $_.T })
}
