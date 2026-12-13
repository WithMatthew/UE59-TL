<#
.SYNOPSIS
  Smoke-test a running editor's MCP server with the engine's own stdlib client.
.EXAMPLE
  .\scripts\Test-Mcp.ps1 -Port 8111
  .\scripts\Test-Mcp.ps1 -Port 8111 -Call list_toolsets
#>
param(
    [int] $Port = 8111,
    [string] $EngineRoot = 'D:\workspace\UnrealEngine',
    [string] $Call = '',
    [string] $Arguments = '{}',
    [int] $WaitSeconds = 300
)
$ErrorActionPreference = 'Stop'
$smoke = Join-Path $EngineRoot 'Engine\Extras\AgentTools\mcp\mcp_smoke.py'
$out = Join-Path $PSScriptRoot "..\logs\mcp-smoke-$Port"
New-Item -ItemType Directory -Force $out | Out-Null

python -I $smoke wait --port $Port --seconds $WaitSeconds
if ($LASTEXITCODE -ne 0) { throw "server on port $Port did not come up" }

$live = @('live', '--port', $Port, '--min-tools', '1', '--out', $out)
if ($Call) { $live += @('--call', $Call, '--arguments', $Arguments) }
python -I $smoke @live
Write-Host "exit=$LASTEXITCODE, artifacts in $out"
