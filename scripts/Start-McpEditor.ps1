<#
.SYNOPSIS
  Launch Unreal Editor with the MCP server on a known port.
.EXAMPLE
  .\scripts\Start-McpEditor.ps1 -Project .\examples\McpLab\McpLab.uproject -Port 8111
#>
param(
    [Parameter(Mandatory)] [string] $Project,
    [int] $Port = 8111,
    [string] $EngineRoot = 'D:\workspace\UnrealEngine',
    [switch] $DisableToolSearch,   # registers every toolset tool as its own MCP tool (finer Claude Code permissions)
    [string[]] $ExtraArgs = @()
)
$ErrorActionPreference = 'Stop'
$editor = Join-Path $EngineRoot 'Engine\Binaries\Win64\UnrealEditor.exe'
if (-not (Test-Path $editor)) { throw "Editor not found: $editor (is the engine built?)" }

$uproject = (Resolve-Path $Project).Path
$editorArgs = @($uproject, '-ModelContextProtocolStartServer', "-ModelContextProtocolPort=$Port")
if ($DisableToolSearch) {
    # Per-run override of a per-user setting, no ini edit.
    $editorArgs += '-ini:EditorPerProjectUserSettings:[/Script/ModelContextProtocol.ModelContextProtocolSettings]:bEnableToolSearch=False'
}
$editorArgs += $ExtraArgs

Write-Host "$editor $($editorArgs -join ' ')"
Start-Process -FilePath $editor -ArgumentList $editorArgs
Write-Host "MCP endpoint (once loaded): http://127.0.0.1:$Port/mcp"
