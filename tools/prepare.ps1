# SPDX-License-Identifier: GPL-2.0-only
[CmdletBinding()]
param([string]$WorkDir = (Join-Path $PSScriptRoot '..\work'))

$ErrorActionPreference = 'Stop'
function Invoke-Git {
  & git @args
  if ($LASTEXITCODE -ne 0) { throw "git failed: $args" }
}
New-Item -ItemType Directory -Force -Path $WorkDir | Out-Null
$WorkDir = (Resolve-Path -LiteralPath $WorkDir).Path
$projects = @(
  @{ name = 'SourcePT'; url = 'https://github.com/sambow23/SourcePT.git'; commit = '307c5d0ed7c8029f80fc662d7664cac9ff8ebdb2'; patch = 'sourcept.patch' },
  @{ name = 'OpenRemix'; url = 'https://github.com/OpenRenderCollective/OpenRemix.git'; commit = '3e4d704f8d12498ba1c2b27569b6343a7e0dd9a3'; patch = 'openremix.patch' }
)
foreach ($project in $projects) {
  $directory = Join-Path $WorkDir $project.name
  $patch = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot ("..\patches\" + $project.patch))).Path
  if (!(Test-Path -LiteralPath $directory)) {
    Invoke-Git clone --no-checkout $project.url $directory
    Invoke-Git -C $directory checkout --detach $project.commit
  }
  $head = (& git -C $directory rev-parse HEAD).Trim()
  if ($LASTEXITCODE -ne 0 -or $head -ne $project.commit) {
    throw "Unexpected checkout in $directory. Choose a fresh work directory."
  }
  & git -C $directory apply --reverse --check $patch 2>$null
  if ($LASTEXITCODE -eq 0) { Write-Output "$($project.name) already patched."; continue }
  Invoke-Git -C $directory apply --check $patch
  Invoke-Git -C $directory apply $patch
  Write-Output "Prepared $directory"
}
Write-Output 'See README.md for dependencies and build commands.'

