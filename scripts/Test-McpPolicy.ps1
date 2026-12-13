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
$env:UE_MCP_GATE_NOLOG = '1'   # policy cases must not pollute the real decision log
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

# Decision log smoke test: one event with a session id into a throwaway LOCALAPPDATA.
$env:UE_MCP_GATE_NOLOG = $null
$realLocal = $env:LOCALAPPDATA
$env:LOCALAPPDATA = Join-Path ([IO.Path]::GetTempPath()) ("ue-mcp-gate-test-" + [guid]::NewGuid())
try {
    $evt = @{ session_id = 's1'; tool_use_id = 'toolu_test'; tool_name = 'mcp__unreal-mcp__call_tool'
              tool_input = @{ toolset_name = 'InputToolset.InputToolset'; tool_name = 'ApplyInput' } } | ConvertTo-Json -Compress
    $null = $evt | powershell.exe -NoProfile -ExecutionPolicy Bypass -File $gate
    $log = Get-Content (Join-Path $env:LOCALAPPDATA 'ue-mcp-audit\decisions.jsonl') -ErrorAction SilentlyContinue | ConvertFrom-Json
    $ok = $log -and $log.tool_use_id -eq 'toolu_test' -and $log.decision -eq 'ask' -and $log.full -eq 'InputToolset.InputToolset.ApplyInput'
    if (-not $ok) { $fail++ }
    '{0} decision log records tool_use_id/decision/full' -f $(if ($ok) { 'PASS' } else { 'FAIL' })
} finally {
    Remove-Item -Recurse -Force $env:LOCALAPPDATA -ErrorAction SilentlyContinue
    $env:LOCALAPPDATA = $realLocal
}
"$($cases.Count) cases + 1 log check, $fail failures"
exit $fail
