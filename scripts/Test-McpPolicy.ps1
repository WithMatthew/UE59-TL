<#
.SYNOPSIS
  Regression test for the Claude Code UE MCP gate policy.
.DESCRIPTION
  Feeds every case in ue-mcp-policy.cases.json ([toolset, tool, expected]) through ue-mcp-gate.ps1
  exactly as Claude Code would (a PreToolUse event for mcp__unreal-mcp__call_tool).
  Use REAL names taken from list_toolsets / describe_toolsets: C++ toolsets are '<Module>.<Class>',
  Python toolsets '<python.module.path>.<Class>'. Exit code = number of failures.
.EXAMPLE
  .\scripts\Test-McpPolicy.ps1
#>
param([string] $HooksDir = (Join-Path $PSScriptRoot '..\examples\claude-code\.claude\hooks'))
$gate = Join-Path $HooksDir 'ue-mcp-gate.ps1'
$cases = Get-Content (Join-Path $HooksDir 'ue-mcp-policy.cases.json') -Raw | ConvertFrom-Json
$fail = 0
foreach ($c in $cases) {
    $toolset, $tool, $expected = $c
    $evt = @{ tool_name = 'mcp__unreal-mcp__call_tool'; tool_input = @{ toolset_name = $toolset; tool_name = $tool } } | ConvertTo-Json -Compress
    $out = $evt | powershell.exe -NoProfile -ExecutionPolicy Bypass -File $gate | ConvertFrom-Json
    $got = $out.hookSpecificOutput.permissionDecision
    $ok = $got -eq $expected
    if (-not $ok) { $fail++ }
    '{0} {1,-6} (want {2,-6}) {3}.{4}' -f $(if ($ok) { 'PASS' } else { 'FAIL' }), $got, $expected, $toolset, $tool
    if (-not $ok) { '       ' + $out.hookSpecificOutput.permissionDecisionReason }
}
"$($cases.Count) cases, $fail failures"
exit $fail
