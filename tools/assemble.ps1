# SPDX-License-Identifier: GPL-2.0-only
[CmdletBinding()]
param(
  [Parameter(Mandatory)][string]$SourcePT,
  [Parameter(Mandatory)][string]$OpenRemix,
  [string]$Output = (Join-Path $PSScriptRoot '..\dist\SFM-RTX')
)

$ErrorActionPreference = 'Stop'
$SourcePT = (Resolve-Path -LiteralPath $SourcePT).Path
$OpenRemix = (Resolve-Path -LiteralPath $OpenRemix).Path
if (Test-Path -LiteralPath $Output) { throw "Output already exists: $Output" }
$files = @(
  @{ source = (Join-Path $SourcePT '_build\sfm-mingw\shaderapidx9.dll'); name = 'shaderapidx9.dll' },
  @{ source = (Join-Path $SourcePT 'bridge\_build\x86\remix_bridge.dll'); name = 'remix_bridge.dll' },
  @{ source = (Join-Path $SourcePT 'bridge\_build\x64\openremix_bridge_host.exe'); name = 'openremix_bridge_host.exe' },
  @{ source = (Join-Path $OpenRemix '_work\build\sfm-native\src\native\remix.dll'); name = 'remix.dll' },
  @{ source = (Join-Path $OpenRemix '_work\build\sfm-native\subprojects\SDL3-3.4.14\SDL3_shared.dll'); name = 'SDL3_shared.dll' }
)
foreach ($file in $files) {
  if (!(Test-Path -LiteralPath $file.source -PathType Leaf)) { throw "Missing build: $($file.source)" }
}
New-Item -ItemType Directory -Path (Join-Path $Output 'bin') -Force | Out-Null
foreach ($file in $files) {
  Copy-Item -LiteralPath $file.source -Destination (Join-Path $Output ('bin\' + $file.name))
}
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
foreach ($name in @('install.ps1', 'install.cmd', 'INSTALL.txt', 'LICENSE.md', 'licenses')) {
  Copy-Item -LiteralPath (Join-Path $root $name) -Destination $Output -Recurse
}
Write-Output "Local package: $Output"
Write-Output 'Before redistribution, review all runtime dependencies, license terms and corresponding source requirements.'

