<#
.SYNOPSIS
  Format, analyze and test everything in zinwe-member (the app and every
  shared package). Optionally build both flavours.

.EXAMPLE
  .\tools\check.ps1          # format + analyze + test
  .\tools\check.ps1 -Build   # ...then debug APKs for dev and prod, one at a time
  .\tools\check.ps1 -Fix     # apply formatting instead of failing on it
  .\tools\check.ps1 -Release # ...plus a prod release APK and its permissions (aapt2)

.NOTES
  Needs Flutter on PATH (C:\flutter\bin) and ANDROID_HOME for -Build.
  Windows PowerShell 5.1 compatible.
#>
param(
  [switch]$Build,
  [switch]$Fix,
  [switch]$Release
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

# The main manifest is what release builds get: debug/profile add INTERNET on
# their own, so a missing line only shows on a release (review a1a #1).
function Test-MainManifest([string]$Path) {
  Write-Host "==> manifest (release permissions, backup rules)" -ForegroundColor Cyan
  $text = Get-Content -Raw -Path $Path
  $missing = @()
  if ($text -notmatch 'android\.permission\.INTERNET') { $missing += 'INTERNET permission' }
  if ($text -notmatch 'android:dataExtractionRules=') { $missing += 'dataExtractionRules' }
  if ($missing.Count -gt 0) {
    Write-Host "    main manifest lacks: $($missing -join ', ')" -ForegroundColor Red
    $failed.Add('manifest')
  }
}

# A prod release APK (debug-signed when key.properties is missing, local
# only) and the permissions aapt2 reads from it.
function Test-ReleasePermissions([string]$AppDir) {
  Write-Host "==> release apk prod + aapt2 permissions" -ForegroundColor Cyan
  # Gradle writes warnings to stderr; under 'Stop' PowerShell 5.1 would turn
  # them into a terminating error. The exit code decides instead.
  $ErrorActionPreference = 'Continue'
  $hasKey = Test-Path (Join-Path $AppDir 'android\key.properties')
  if (-not $hasKey) { $env:ZINWE_ALLOW_DEBUG_SIGNING = 'true' }
  Push-Location $AppDir
  try {
    flutter build apk --release --flavor prod
    if ($LASTEXITCODE -ne 0) { $failed.Add('release apk prod'); return }
  } finally {
    Pop-Location
    Remove-Item Env:ZINWE_ALLOW_DEBUG_SIGNING -ErrorAction SilentlyContinue
  }
  $apk = Join-Path $AppDir 'build\app\outputs\flutter-apk\app-prod-release.apk'
  $aapt = Get-ChildItem -Path (Join-Path $env:ANDROID_HOME 'build-tools') -Filter 'aapt2.exe' -Recurse |
    Sort-Object FullName -Descending | Select-Object -First 1
  if ($null -eq $aapt) { Write-Host '    aapt2 not found' -ForegroundColor Red; $failed.Add('aapt2'); return }
  $perms = & $aapt.FullName dump permissions $apk
  $perms | ForEach-Object { Write-Host "    $_" }
  if (-not ($perms -match 'android\.permission\.INTERNET')) {
    Write-Host '    release APK has no INTERNET permission' -ForegroundColor Red
    $failed.Add('release permissions')
  }
}

Invoke-Step 'pub get' $root { flutter pub get }
Test-MainManifest (Join-Path $root 'app\android\app\src\main\AndroidManifest.xml')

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

if ($Release) {
  Test-ReleasePermissions (Join-Path $root 'app')
}

if ($failed.Count -gt 0) {
  Write-Host ''
  Write-Host "FAILED: $($failed -join ', ')" -ForegroundColor Red
  exit 1
}
Write-Host ''
Write-Host 'All checks passed.' -ForegroundColor Green
