<#
  PreToolUse gate for the Unreal Editor MCP server (Claude Code hook).

  Why: with UE's default Tool Search, every toolset tool is invoked through ONE MCP tool,
  mcp__unreal-mcp__call_tool, so Claude Code permission rules cannot tell execute_python from a
  harmless getter. This hook looks inside tool_input (toolset_name + tool_name) and decides.
  It also works with Tool Search off (tool_name is then mcp__unreal-mcp__<Toolset.Tool>).

  Contract (Claude Code hooks): JSON on stdin; print a JSON decision on stdout; exit 0.
  Configure with "onFailure": "block" so a crashing hook does not fail open.
#>
$ErrorActionPreference = 'Stop'
$policyPath = Join-Path $PSScriptRoot 'ue-mcp-policy.json'
$serverPrefix = 'mcp__unreal-mcp__'

function Write-Decision([string] $decision, [string] $reason) {
    @{ hookSpecificOutput = @{
        hookEventName            = 'PreToolUse'
        permissionDecision       = $decision
        permissionDecisionReason = $reason
    } } | ConvertTo-Json -Compress -Depth 5
    exit 0
}

$event = [Console]::In.ReadToEnd() | ConvertFrom-Json
$mcpTool = [string] $event.tool_name
if (-not $mcpTool.StartsWith($serverPrefix)) { exit 0 }   # not ours: no opinion
$short = $mcpTool.Substring($serverPrefix.Length)

# Discovery meta-tools are read-only.
if ($short -in @('list_toolsets', 'describe_toolsets', 'describe_tools')) {
    Write-Decision 'allow' "UE MCP discovery tool '$short'"
}

if ($short -eq 'call_tool') {
    $toolset = [string] $event.tool_input.toolset_name
    $tool = [string] $event.tool_input.tool_name
    if (-not $tool) { Write-Decision 'deny' 'call_tool without tool_name' }
    $full = if ($toolset) { "$toolset.$tool" } else { $tool }
} else {
    $full = $short   # Tool Search off: the MCP tool name is the toolset tool name
}

$policy = Get-Content $policyPath -Raw | ConvertFrom-Json
$opts = [System.Text.RegularExpressions.RegexOptions]::IgnoreCase
foreach ($decision in 'deny', 'allow', 'ask') {
    foreach ($pattern in @($policy.$decision)) {
        if ($pattern -and [regex]::IsMatch($full, $pattern, $opts)) {
            Write-Decision $decision "UE MCP policy: '$full' matched $decision pattern '$pattern'"
        }
    }
}
Write-Decision ([string] $policy.default) "UE MCP policy: '$full' matched no pattern (default)"
