<#
.SYNOPSIS
  Who approved what: joins the gate's decisions.jsonl with the PostToolUse audit.jsonl.
.DESCRIPTION
  Outcome per gated call:
    auto        policy allowed it, the tool ran
    approved    policy asked, a PostToolUse record exists -> a human clicked allow
    not-run     policy asked, no PostToolUse record -> rejected by the human, or the call failed
    denied      policy denied it
  Joined on tool_use_id. Records written before lesson 2 have no tool_use_id and are skipped.
.EXAMPLE
  .\scripts\Show-McpDecisions.ps1 -Last 30
  .\scripts\Show-McpDecisions.ps1 -Session <id> | Group-Object outcome
#>
param([int] $Last = 50, [string] $Session)
$dir = Join-Path $env:LOCALAPPDATA 'ue-mcp-audit'
function Read-Jsonl([string] $path) {
    if (-not (Test-Path $path)) { return @() }
    Get-Content $path -Encoding utf8 | ForEach-Object { try { $_.TrimStart([char]0xFEFF) | ConvertFrom-Json } catch {} }
}
$ran = @{}
foreach ($a in Read-Jsonl (Join-Path $dir 'audit.jsonl')) { if ($a.tool_use_id) { $ran[$a.tool_use_id] = $a } }
$rows = foreach ($d in Read-Jsonl (Join-Path $dir 'decisions.jsonl')) {
    if (-not $d.tool_use_id) { continue }
    if ($Session -and $d.session -ne $Session) { continue }
    $outcome = switch ($d.decision) {
        'allow' { 'auto' }
        'deny'  { 'denied' }
        'ask'   { if ($ran.ContainsKey($d.tool_use_id)) { 'approved' } else { 'not-run' } }
        default { $d.decision }
    }
    [pscustomobject]@{ ts = $d.ts.Substring(11, 8); outcome = $outcome; tool = $d.full; session = $d.session.Substring(0, [Math]::Min(8, "$($d.session)".Length)) }
}
$rows | Select-Object -Last $Last | Format-Table -AutoSize
$rows | Group-Object outcome | Select-Object Name, Count | Format-Table -AutoSize
