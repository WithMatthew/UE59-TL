<#
.SYNOPSIS
  Point a .uproject at the locally registered source-built engine.
.DESCRIPTION
  Reads HKCU\Software\Epic Games\Unreal Engine\Builds, finds the GUID whose value is the
  given engine root, and writes it to the project's EngineAssociation field.
#>
param(
    [Parameter(Mandatory)] [string] $Project,
    [string] $EngineRoot = 'D:/workspace/UnrealEngine'
)
$ErrorActionPreference = 'Stop'

$key = 'HKCU:\Software\Epic Games\Unreal Engine\Builds'
$builds = Get-ItemProperty -Path $key
$norm = { param($p) ($p -replace '\\', '/').TrimEnd('/').ToLowerInvariant() }
$guid = $builds.PSObject.Properties |
    Where-Object { $_.Name -like '{*}' -and (& $norm $_.Value) -eq (& $norm $EngineRoot) } |
    Select-Object -First 1 -ExpandProperty Name
if (-not $guid) { throw "Engine root '$EngineRoot' is not registered under $key. Run UnrealVersionSelector /register from the engine." }

$path = (Resolve-Path $Project).Path
$json = Get-Content $path -Raw | ConvertFrom-Json
$json.EngineAssociation = $guid
$json | ConvertTo-Json -Depth 10 | Set-Content -Path $path -Encoding utf8
Write-Host "EngineAssociation = $guid -> $path"
