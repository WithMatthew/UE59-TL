<#
  PostToolUse audit log for the Unreal Editor MCP server (Claude Code hook).
  Appends one JSON line per call to %LOCALAPPDATA%\ue-mcp-audit\audit.jsonl (outside any repo).
  Ship that file to your central log pipeline if you need team-wide auditing.
  Never blocks: audit must not change behaviour.
#>
try {
    $event = [Console]::In.ReadToEnd() | ConvertFrom-Json
    $dir = Join-Path $env:LOCALAPPDATA 'ue-mcp-audit'
    New-Item -ItemType Directory -Force $dir | Out-Null

    $resp = $event.tool_response | ConvertTo-Json -Compress -Depth 6
    $record = [ordered]@{
        ts          = (Get-Date).ToUniversalTime().ToString('o')
        user        = $env:USERNAME
        host        = $env:COMPUTERNAME
        session     = $event.session_id
        tool_use_id = $event.tool_use_id
        cwd         = $event.cwd
        mcp_tool    = $event.tool_name
        toolset     = $event.tool_input.toolset_name
        tool        = $event.tool_input.tool_name
        input       = $event.tool_input
        duration_ms = $event.duration_ms
        # Truncate: results can hold large JSON or base64 images.
        response    = if ($resp.Length -gt 4000) { $resp.Substring(0, 4000) + '...<truncated>' } else { $resp }
    }
    ($record | ConvertTo-Json -Compress -Depth 8) | Add-Content -Path (Join-Path $dir 'audit.jsonl') -Encoding utf8
} catch {
    # Swallow: an audit failure must not break the session.
}
exit 0
