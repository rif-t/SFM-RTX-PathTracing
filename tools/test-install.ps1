# SPDX-License-Identifier: GPL-2.0-only
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$temp = Join-Path ([IO.Path]::GetTempPath()) ('sfm-rtx-test-' + [guid]::NewGuid().ToString('N'))
try {
  $package = Join-Path $temp 'package'
  $game = Join-Path $temp 'game'
  New-Item -ItemType Directory -Path (Join-Path $package 'bin'), (Join-Path $game 'bin') -Force | Out-Null
  Copy-Item -LiteralPath (Join-Path $root 'install.ps1') -Destination $package
  Set-Content -LiteralPath (Join-Path $game 'sfm.exe') -Value 'test'
  Set-Content -LiteralPath (Join-Path $game 'bin\shaderapidx9.dll') -Value 'original'
  foreach ($name in @('shaderapidx9.dll', 'remix_bridge.dll', 'openremix_bridge_host.exe', 'remix.dll', 'SDL3_shared.dll')) {
    Set-Content -LiteralPath (Join-Path $package ('bin\' + $name)) -Value ("test " + $name)
  }
  $installer = Join-Path $package 'install.ps1'
  & $installer -Game $game
  if ((Get-Content -Raw (Join-Path $game 'bin\shaderapidx9_orig.dll')).Trim() -ne 'original') { throw 'Original shader not preserved.' }
  if (!(Test-Path (Join-Path $game 'bin\openremix\remix.dll'))) { throw 'Runtime missing.' }
  $backup = Get-ChildItem (Join-Path $game 'bin\sfm-export-backups') -Directory | Select-Object -First 1
  & $installer -Game $game -Rollback $backup.FullName
  if ((Get-Content -Raw (Join-Path $game 'bin\shaderapidx9.dll')).Trim() -ne 'original') { throw 'Original shader not restored.' }
  if (Test-Path (Join-Path $game 'bin\shaderapidx9_orig.dll')) { throw 'New original copy was not removed.' }
  if (Test-Path (Join-Path $game 'bin\openremix\remix.dll')) { throw 'New runtime was not removed.' }
  Write-Output 'Installer and rollback test passed.'
} finally {
  if (Test-Path -LiteralPath $temp) { Remove-Item -LiteralPath $temp -Recurse -Force }
}

