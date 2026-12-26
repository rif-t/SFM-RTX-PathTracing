# SPDX-License-Identifier: GPL-2.0-only
[CmdletBinding()]
param(
  [string]$Game,
  [string]$Rollback
)

$ErrorActionPreference = 'Stop'
if (Get-Process -Name sfm,openremix_bridge_host -ErrorAction SilentlyContinue) {
  throw 'Close Source Filmmaker and the OpenRemix host before continuing.'
}

function Find-Game {
  $steam = Get-ItemPropertyValue -Path 'HKCU:\Software\Valve\Steam' -Name SteamPath -ErrorAction SilentlyContinue
  $libraries = @()
  if ($steam) {
    $libraries += $steam
    $config = Join-Path $steam 'steamapps\libraryfolders.vdf'
    if (Test-Path -LiteralPath $config) {
      $content = Get-Content -Raw -LiteralPath $config
      foreach ($match in [regex]::Matches($content, '"path"\s+"([^"]+)"')) {
        $libraries += $match.Groups[1].Value.Replace('\\', '\')
      }
    }
  }
  $candidates = @(@(foreach ($library in $libraries) {
    $path = Join-Path $library 'steamapps\common\SourceFilmmaker\game'
    if (Test-Path -LiteralPath (Join-Path $path 'sfm.exe') -PathType Leaf) { $path }
  }) | Select-Object -Unique)
  if (@($candidates).Count -ne 1) { throw 'Cannot identify one SFM installation. Run install.ps1 -Game <path to game folder>.' }
  return $candidates[0]
}
if (!$Game) { $Game = Find-Game }
$gameRoot = (Resolve-Path -LiteralPath $Game).Path
if (!(Test-Path -LiteralPath (Join-Path $gameRoot 'sfm.exe') -PathType Leaf)) {
  throw 'The game directory must contain sfm.exe.'
}

$allowed = @('bin\shaderapidx9.dll', 'bin\shaderapidx9_orig.dll', 'bin\remix_bridge.dll',
  'bin\openremix\openremix_bridge_host.exe', 'bin\openremix\remix.dll', 'bin\openremix\SDL3_shared.dll')
function Restore-ExportFiles([string]$Directory, [switch]$Partial) {
  $manifest = Get-Content -Raw -LiteralPath (Join-Path $Directory 'manifest.json') | ConvertFrom-Json
  if ($manifest.game -ne $gameRoot) { throw 'Backup belongs to a different game directory.' }
  foreach ($entry in $manifest.files) {
    $expectedBackup = ($entry.target -replace '[\\/]', '__') + '.bak'
    if ($entry.target -notin $allowed -or $entry.backup -ne $expectedBackup) { throw 'Invalid backup manifest.' }
    $target = Join-Path $gameRoot $entry.target
    $backup = Join-Path $Directory $entry.backup
    if ($entry.existed -and (Get-FileHash -Algorithm SHA256 -LiteralPath $backup).Hash -ne $entry.originalHash) {
      throw "Backup checksum mismatch: $backup"
    }
    if (!$Partial -and (Test-Path -LiteralPath $target -PathType Leaf)) {
      $hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $target).Hash
      if ($hash -ne $entry.installedHash -and $hash -ne $entry.originalHash) {
        throw "File changed since installation: $target"
      }
    }
  }
  foreach ($entry in $manifest.files) {
    $target = Join-Path $gameRoot $entry.target
    if ($entry.existed) {
      Copy-Item -LiteralPath (Join-Path $Directory $entry.backup) -Destination $target -Force
    } elseif (Test-Path -LiteralPath $target -PathType Leaf) {
      Remove-Item -LiteralPath $target
    }
  }
  Write-Output "Restored files from $Directory"
}
if ($Rollback) {
  Restore-ExportFiles (Resolve-Path -LiteralPath $Rollback).Path
  return
}

$files = @(
  @{ source = (Join-Path $PSScriptRoot 'bin\shaderapidx9.dll'); target = 'bin\shaderapidx9.dll' },
  @{ source = (Join-Path $PSScriptRoot 'bin\remix_bridge.dll'); target = 'bin\remix_bridge.dll' },
  @{ source = (Join-Path $PSScriptRoot 'bin\openremix_bridge_host.exe'); target = 'bin\openremix\openremix_bridge_host.exe' },
  @{ source = (Join-Path $PSScriptRoot 'bin\remix.dll'); target = 'bin\openremix\remix.dll' },
  @{ source = (Join-Path $PSScriptRoot 'bin\SDL3_shared.dll'); target = 'bin\openremix\SDL3_shared.dll' }
)
$shader = Join-Path $gameRoot 'bin\shaderapidx9.dll'
$original = Join-Path $gameRoot 'bin\shaderapidx9_orig.dll'
if (!(Test-Path -LiteralPath $shader -PathType Leaf)) { throw 'Missing original shaderapidx9.dll. Verify SFM files in Steam first.' }
foreach ($file in $files) {
  if (!(Test-Path -LiteralPath $file.source -PathType Leaf)) { throw "Missing package file: $($file.source)" }
}
if (!(Test-Path -LiteralPath $original -PathType Leaf)) {
  if ((Get-FileHash -LiteralPath $shader).Hash -eq (Get-FileHash -LiteralPath $files[0].source).Hash) {
    throw 'The original shader DLL is missing. Verify SFM files in Steam first.'
  }
  $files = @(@{ source = $shader; target = 'bin\shaderapidx9_orig.dll' }) + $files
}
$backupRoot = Join-Path $gameRoot ('bin\sfm-export-backups\' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '-' + [guid]::NewGuid().ToString('N').Substring(0,8))
New-Item -ItemType Directory -Path $backupRoot -Force | Out-Null
New-Item -ItemType Directory -Path (Join-Path $gameRoot 'bin\openremix') -Force | Out-Null
$entries = @()
foreach ($file in $files) {
  $target = Join-Path $gameRoot $file.target
  $existed = Test-Path -LiteralPath $target -PathType Leaf
  $backup = ($file.target -replace '[\\/]', '__') + '.bak'
  $originalHash = $null
  if ($existed) {
    Copy-Item -LiteralPath $target -Destination (Join-Path $backupRoot $backup)
    $originalHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $target).Hash
  }
  $entries += @{ target = $file.target; backup = $backup; existed = $existed; originalHash = $originalHash; installedHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $file.source).Hash }
}
@{ game = $gameRoot; files = $entries } | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $backupRoot 'manifest.json') -Encoding UTF8
try {
  foreach ($file in $files) { Copy-Item -LiteralPath $file.source -Destination (Join-Path $gameRoot $file.target) -Force }
  foreach ($entry in $entries) {
    if ((Get-FileHash -Algorithm SHA256 -LiteralPath (Join-Path $gameRoot $entry.target)).Hash -ne $entry.installedHash) {
      throw "Installed checksum mismatch: $($entry.target)"
    }
  }
} catch {
  Restore-ExportFiles $backupRoot -Partial
  throw
}
Write-Output "Installed. Backup: $backupRoot"
Write-Output "To roll back: & `"$PSCommandPath`" -Game `"$gameRoot`" -Rollback `"$backupRoot`""

