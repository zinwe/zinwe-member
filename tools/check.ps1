<#
.SYNOPSIS
  Format, analyze and test everything in zinwe-member (the app and every
  shared package). Optionally build both flavours.

.EXAMPLE
  .\tools\check.ps1          # format + analyze + test
  .\tools\check.ps1 -Build   # ...then debug APKs for dev and prod, one at a time
  .\tools\check.ps1 -Fix     # apply formatting instead of failing on it

.NOTES
  Needs Flutter on PATH (C:\flutter\bin) and ANDROID_HOME for -Build.
  Windows PowerShell 5.1 compatible.
#>
param(
  [switch]$Build,
  [switch]$Fix
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$failed = New-Object System.Collections.Generic.List[string]

function Invoke-Step([string]$Name, [string]$Dir, [scriptblock]$Command) {
  Write-Host "==> $Name" -ForegroundColor Cyan
  Push-Location $Dir
  try {
    & $Command
    if ($LASTEXITCODE -ne 0) { $failed.Add($Name) }
  } finally {
    Pop-Location
  }
}

Invoke-Step 'pub get' $root { flutter pub get }

if ($Fix) {
  Invoke-Step 'format (fix)' $root { dart format . }
} else {
  Invoke-Step 'format' $root { dart format --set-exit-if-changed . }
}

# Pure Dart packages use dart analyze / dart test; Flutter ones use flutter.
$targets = @(
  @{ Name = 'zinwe_api';      Dir = 'packages\zinwe_api';      Dart = $true },
  @{ Name = 'zinwe_core';     Dir = 'packages\zinwe_core';     Dart = $false },
  @{ Name = 'zinwe_ui';       Dir = 'packages\zinwe_ui';       Dart = $false },
  @{ Name = 'zinwe_features'; Dir = 'packages\zinwe_features'; Dart = $false },
  @{ Name = 'app';            Dir = 'app';                     Dart = $false }
)

foreach ($t in $targets) {
  $dir = Join-Path $root $t.Dir
  if ($t.Dart) {
    Invoke-Step "analyze $($t.Name)" $dir { dart analyze --fatal-infos }
  } else {
    Invoke-Step "analyze $($t.Name)" $dir { flutter analyze --fatal-infos }
  }
  if (Test-Path (Join-Path $dir 'test')) {
    if ($t.Dart) {
      Invoke-Step "test $($t.Name)" $dir { dart test }
    } else {
      Invoke-Step "test $($t.Name)" $dir { flutter test }
    }
  } else {
    Write-Host "    (no tests in $($t.Name) yet)" -ForegroundColor DarkGray
  }
}

if ($Build) {
  $app = Join-Path $root 'app'
  foreach ($flavor in @('dev', 'prod')) {
    Invoke-Step "build apk debug $flavor" $app { flutter build apk --debug --flavor $flavor }
  }
}

if ($failed.Count -gt 0) {
  Write-Host ''
  Write-Host "FAILED: $($failed -join ', ')" -ForegroundColor Red
  exit 1
}
Write-Host ''
Write-Host 'All checks passed.' -ForegroundColor Green
