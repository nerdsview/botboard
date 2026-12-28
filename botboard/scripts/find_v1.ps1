# NerdsView search, version 1 (chunk 6, D27).
# Finds old decisions, dropped ideas, lessons, processes, notes and saved chats, so a chat reads only the
# entries it needs. PowerShell 5.1 only; no Python or Node.
#   Search:  find_v1.ps1 -Project "<folder>" -Words "chapter 10 rewrite" [-Tag research] [-Top 8] [-NoChats]
#   Index:   find_v1.ps1 -Project "<folder>" -Index     (rewrites BotBoard\INDEX.md: every entry, its tags)
param(
  [string]$Project = (Get-Location).Path,
  [string]$Words = '',
  [string]$Tag = '',
  [int]$Top = 8,
  [switch]$Index,
  [switch]$NoChats
)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
try { $Project = (Resolve-Path -LiteralPath $Project).Path } catch {}
$base = Join-Path $Project 'BotBoard'
if (-not (Test-Path -LiteralPath (Join-Path $base 'START_PAGE.md'))) { Write-Output "No Bot Board in $Project."; exit 0 }

$stop = @('the','and','for','with','that','this','what','did','was','were','are','our','you','have','has','had',
  'from','about','why','how','when','where','which','who','not','but','any','all','can','its','into','then','than',
  'they','them','there','their','been','will','would','should','could','did','does','didn','dont','just','some')

function Get-Stem([string]$w) {
  $w = $w.ToLowerInvariant()
  foreach ($suf in @('ing', 'ed', 'es', 's')) {
    if ($w.Length -gt ($suf.Length + 3) -and $w.EndsWith($suf)) { return $w.Substring(0, $w.Length - $suf.Length) }
  }
  return $w
}

function Get-Tags([string]$s) {
  if (-not $s) { return @() }
  return @($s -split '[,;#]' | ForEach-Object { $_.Trim().Trim('*').Trim().ToLowerInvariant() } | Where-Object { $_ -and $_ -notmatch '^\{' })
}

# Split one file into entries: "##"/"###" sections, table rows, or (saved chats) one entry per message.
function Get-Blocks([string]$path, [string]$kind, [double]$w) {
  $lines = [IO.File]::ReadAllLines($path, [Text.Encoding]::UTF8)
  $out = New-Object System.Collections.Generic.List[object]
  $cur = $null; $hdr = $null; $tagCol = -1; $fileTags = ''
  if ($kind -eq 'chat') {   # saved chats: the AI that ran it, and the file's automatic tags, apply to every message
    foreach ($l in ($lines | Select-Object -First 6)) {
      if ($l -match '^# Chat: (\S+),') { $kind = "chat ($($Matches[1]))" }
      if ($l -match '^Tags \(auto\): (.+)$') { $fileTags = $Matches[1] }
    }
  }
  for ($i = 0; $i -lt $lines.Length; $i++) {
    $l = $lines[$i]
    if ($l -match '^\s*\|') {
      $cur = $null
      if ($l -match '^\s*\|[\s:|-]+\|\s*$') { continue }                     # separator row
      $cells = @(($l.Trim().Trim('|')) -split '\|' | ForEach-Object { $_.Trim() })
      if ($null -eq $hdr) {
        $hdr = $cells; $tagCol = -1
        for ($c = 0; $c -lt $cells.Count; $c++) { if ($cells[$c] -match '^(?i)\**tags\**$') { $tagCol = $c } }
        continue
      }
      if ($l -match '\{[A-Za-z_ ]{3,}\}') { continue }                       # template placeholder row
      $tags = if ($tagCol -ge 0 -and $tagCol -lt $cells.Count) { $cells[$tagCol] } else { '' }
      $out.Add([pscustomobject]@{ File = $path; Line = $i + 1; Kind = $kind; W = $w; Title = ($cells -join ' | '); Text = $l; Tags = $tags })
      continue
    }
    $hdr = $null
    $isStart = ($l -match '^#{2,3} ') -or ($kind -like 'chat*' -and $l -match '^\*\*(Owner|AI)[^*]*:\*\*')
    if ($isStart) {
      if ($l -match '\{[A-Za-z_ ]{3,}\}') { $cur = $null; continue }          # template placeholder entry
      $cur = [pscustomobject]@{ File = $path; Line = $i + 1; Kind = $kind; W = $w; Title = $l.Trim(); Text = $l; Tags = $fileTags }
      $out.Add($cur); continue
    }
    if ($cur) {
      $cur.Text += "`n" + $l
      if ($l -match '^\s*[-*]?\s*\**Tags\**\s*:\s*\**\s*(.+)$') { $cur.Tags = $Matches[1] }
    }
  }
  return $out
}

# What to search, and how much each kind counts.
$sources = New-Object System.Collections.Generic.List[object]
function Add-Src([string]$p, [string]$k, [double]$w) { if (Test-Path -LiteralPath $p -PathType Leaf) { $sources.Add(@($p, $k, $w)) } }
Add-Src (Join-Path $base 'DECISIONS.md') 'decision' 1.5
Add-Src (Join-Path $base 'RULED_OUT.md') 'ruled out' 1.5
Add-Src (Join-Path $base 'LESSONS.md') 'lesson' 1.5
Get-ChildItem -LiteralPath (Join-Path $base 'How we do things') -Filter *.md -ErrorAction SilentlyContinue |
  Where-Object { $_.Name -ne 'README.md' } | ForEach-Object { Add-Src $_.FullName 'process' 1.3 }
Add-Src (Join-Path $base 'MADE.md') 'made' 1.3
Add-Src (Join-Path $base 'PLAN.md') 'plan' 1.0
Add-Src (Join-Path $base 'CATCH_UP.md') 'catch-up' 1.0
Add-Src (Join-Path $base 'SOURCES.md') 'source' 1.0
Add-Src (Join-Path $base 'WAITING.md') 'waiting' 1.0
Add-Src (Join-Path $base 'PROJECT_WORDS.md') 'word' 1.0
$about = Join-Path $(if ($env:NERDSVIEW_HOME) { $env:NERDSVIEW_HOME } else { Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'BotBoard' }) 'About you.md'
if (-not $Index) { Add-Src $about 'about you' 1.2 }
if (-not $Index -and -not $NoChats) {
  Get-ChildItem -LiteralPath (Join-Path $base 'saved_chats') -Filter *.md -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -ne 'INDEX.md' } | ForEach-Object { Add-Src $_.FullName 'chat' 0.6 }
  # What a Claude Project's chats copied over, word for word (12-27).
  Get-ChildItem -LiteralPath (Join-Path $base 'Transcript') -Filter *.md -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -notmatch '(?i)^(00|README|INDEX)' } | ForEach-Object { Add-Src $_.FullName 'project chat' 0.6 }
}

$blocks = New-Object System.Collections.Generic.List[object]
foreach ($s in $sources) { try { foreach ($b in (Get-Blocks $s[0] $s[1] $s[2])) { $blocks.Add($b) } } catch {} }

# D33: an entry nobody tagged gets automatic tags from the project's tag list (shown as "auto").
. (Join-Path $PSScriptRoot 'nv_common.ps1')
$tagList = Get-TagList $base
foreach ($b in $blocks) {
  $isAuto = $false
  if (-not (Get-Tags $b.Tags) -and $tagList.Count -gt 0 -and $b.Kind -notlike '*chat*') {
    $a = @(Get-AutoTags $b.Text $tagList 2 1)
    if ($a.Count -gt 0) { $b.Tags = $a -join ', '; $isAuto = $true }
  }
  if ($b.Kind -like 'chat*' -and $b.Tags) { $isAuto = $true }
  $b | Add-Member -NotePropertyName Auto -NotePropertyValue $isAuto -Force
}

function Get-Rel([string]$p) {
  if ($p.StartsWith($Project, [StringComparison]::OrdinalIgnoreCase)) { return $p.Substring($Project.TrimEnd('\').Length).TrimStart('\') }
  return $p
}

# ---- Index mode: one line per entry, with its tags. Numbers are for this listing only.
if ($Index) {
  $sb = New-Object System.Text.StringBuilder
  [void]$sb.AppendLine('# Index (made by the search step; do not edit by hand)')
  [void]$sb.AppendLine('')
  [void]$sb.AppendLine("Rebuilt $(Get-Date -Format 'yyyy-MM-dd h:mm tt'). Numbers are for this listing only. It rebuilds itself when a chat starts or ends; a little behind is fine, and nothing the owner needs to hear about.")
  [void]$sb.AppendLine('')
  [void]$sb.AppendLine('| # | Kind | Entry | Tags | Where |')
  [void]$sb.AppendLine('|---|---|---|---|---|')
  $n = 0; $untagged = 0; $autoN = 0
  $count = @{}; $kinds = @{}
  foreach ($b in $blocks) {
    $n++
    foreach ($g in (Get-Tags $b.Tags)) { $count[$g] = 1 + [int]$count[$g]; if (-not $kinds[$g]) { $kinds[$g] = @{} }; $kinds[$g][$b.Kind] = 1 }
    $t = (Get-Tags $b.Tags) -join ', '
    if (-not $t) { $untagged++; $t = '(none)' } elseif ($b.Auto) { $autoN++; $t = "auto: $t" }
    $title = ($b.Title -replace '^#+\s*', '' -replace '\|', '/')
    if ($title.Length -gt 90) { $title = $title.Substring(0, 87) + '...' }
    [void]$sb.AppendLine("| $n | $($b.Kind) | $title | $t | $(Get-Rel $b.File):$($b.Line) |")
  }
  [void]$sb.AppendLine('')
  [void]$sb.AppendLine("Untagged: $untagged of $n entries. Tagged automatically: $autoN (check them when you pass by).")
  $chatIdx = Join-Path $base 'saved_chats\INDEX.md'
  if (Test-Path -LiteralPath $chatIdx) {
    $nc = @(Get-Content -LiteralPath $chatIdx -Encoding UTF8 | Where-Object { $_ -match '^\| \d{4}-' }).Count
    [void]$sb.AppendLine("Saved chats (every AI): $nc, listed with their tags in ``saved_chats\INDEX.md``.")
    foreach ($l in (Get-Content -LiteralPath $chatIdx -Encoding UTF8 | Where-Object { $_ -match '^\| \d{4}-' })) {
      $c = @($l.Trim('|') -split '\|' | ForEach-Object { $_.Trim() })
      foreach ($g in (Get-Tags $c[2])) { $count[$g] = 1 + [int]$count[$g]; if (-not $kinds[$g]) { $kinds[$g] = @{} }; $kinds[$g]["chat ($($c[1]))"] = 1 }
    }
  }
  # Tag overview: what the project knows, by topic.
  [void]$sb.AppendLine('').AppendLine('## Tags').AppendLine('').AppendLine('| Tag | Entries | Kinds |').AppendLine('|---|---|---|')
  foreach ($k in ($count.Keys | Sort-Object { -$count[$_] }, { $_ })) {
    $mark = if ($tagList -notcontains $k) { ' (not on the tag list)' } else { '' }
    [void]$sb.AppendLine("| $k$mark | $($count[$k]) | $(($kinds[$k].Keys | Sort-Object) -join ', ') |")
  }
  foreach ($k in ($tagList | Where-Object { -not $count.ContainsKey($_) })) { [void]$sb.AppendLine("| $k | 0 | |") }
  [IO.File]::WriteAllText((Join-Path $base 'INDEX.md'), $sb.ToString(), (New-Object System.Text.UTF8Encoding($false)))
  Write-Output "Index rebuilt: $n entries, $untagged untagged, $autoN tagged automatically, $($count.Count) tags."
  exit 0
}

# ---- Search mode.
$terms = @(($Words -split '[^\p{L}\p{N}]+') | Where-Object { $_ } | ForEach-Object { $_.ToLowerInvariant() } |
  Where-Object { (($_.Length -ge 3) -or ($_ -match '\d')) -and ($stop -notcontains $_) } | ForEach-Object { Get-Stem $_ } | Select-Object -Unique)
$wantTag = $Tag.Trim().ToLowerInvariant()
if ($terms.Count -eq 0 -and -not $wantTag) { Write-Output 'Give some words to search for (or -Tag).'; exit 0 }
$rx = @{}
foreach ($t in $terms) { $rx[$t] = New-Object regex ('(?<![\p{L}\p{N}])' + [regex]::Escape($t) + '[\p{L}]*'), 'IgnoreCase' }
$need = [math]::Max(1, [math]::Ceiling($terms.Count / 2))

$hits = New-Object System.Collections.Generic.List[object]
foreach ($b in $blocks) {
  $tags = Get-Tags $b.Tags
  if ($wantTag -and ($tags -notcontains $wantTag)) { continue }
  $found = 0; $inTitle = 0; $tagHit = 0
  foreach ($t in $terms) {
    if ($rx[$t].IsMatch($b.Text)) { $found++ }
    if ($rx[$t].IsMatch($b.Title)) { $inTitle++ }
    foreach ($g in $tags) { if ((Get-Stem $g) -eq $t) { $tagHit++; break } }
  }
  if ($terms.Count -gt 0 -and ($found + $tagHit) -lt $need) { continue }
  $score = ($found + $tagHit + 0.5 * $inTitle) * $b.W
  if ($terms.Count -eq 0) { $score = $b.W }
  $hits.Add([pscustomobject]@{ B = $b; Score = $score; Found = $found })
}

$label = (@($terms) + @($(if ($wantTag) { "tag:$wantTag" }))) -join ', '
Write-Output ("Searched {0} files, {1} entries for: {2}." -f $sources.Count, $blocks.Count, $label)
if ($hits.Count -eq 0) { Write-Output 'Found nothing. Say so plainly; do not guess.'; exit 0 }
$shown = $hits | Sort-Object -Property @{ Expression = 'Score'; Descending = $true }, @{ Expression = { $_.B.W }; Descending = $true }, @{ Expression = { $_.B.Line }; Descending = $true } | Select-Object -First $Top
$i = 0
foreach ($h in $shown) {
  $i++; $b = $h.B
  $t = (Get-Tags $b.Tags) -join ', '
  $title = ($b.Title -replace '^#+\s*', '')
  if ($title.Length -gt 120) { $title = $title.Substring(0, 117) + '...' }
  Write-Output ("{0}. [{1}] {2}:{3}{4}" -f $i, $b.Kind, (Get-Rel $b.File), $b.Line, $(if ($t) { $(if ($b.Auto) { "  tags (auto): $t" } else { "  tags: $t" }) } else { '' }))
  Write-Output ("   $title")
  # One line of the entry that matched, if the title didn't.
  if ($terms.Count -gt 0) {
    foreach ($ln in ($b.Text -split "`n" | Select-Object -Skip 1)) {
      $m = $false; foreach ($tt in $terms) { if ($rx[$tt].IsMatch($ln)) { $m = $true; break } }
      if ($m) { $s = $ln.Trim(); if ($s.Length -gt 160) { $s = $s.Substring(0, 157) + '...' }; Write-Output "   > $s"; break }
    }
  }
}
if ($hits.Count -gt $Top) { Write-Output ("({0} more; add words or -Tag to narrow.)" -f ($hits.Count - $Top)) }
exit 0
