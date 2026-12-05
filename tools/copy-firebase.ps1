<#
.SYNOPSIS
  Copies the Zinwe app's Firebase config (google-services.json) from the vault
  into the Android flavour folders, so the google-services Gradle plugin turns on.

.DESCRIPTION
  Source folder: ..\.claude\vault\firebase\ (next to this repo). The vault is
  never committed and its files are never printed. The destination files are
  gitignored; this script checks that before copying.

  dev  -> app\android\app\src\dev\google-services.json   (io.zinwe.app.dev)
  prod -> app\android\app\src\prod\google-services.json  (io.zinwe.app)

  The file names in the vault are parameters because the vault, not this repo,
  decides them. Defaults follow google-services-<package id>.json.

.EXAMPLE
  .\tools\copy-firebase.ps1
  .\tools\copy-firebase.ps1 -DevFile my-dev.json -ProdFile my-prod.json
  .\tools\copy-firebase.ps1 -Flavor dev
#>
param(
  [string]$VaultDir = (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) '.claude\vault\firebase'),
  [string]$DevFile = 'google-services-io.zinwe.app.dev.json',
  [string]$ProdFile = 'google-services-io.zinwe.app.json',
  [ValidateSet('both', 'dev', 'prod')]
  [string]$Flavor = 'both'
)

$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
$flavourDir = Join-Path $repo 'app\android\app\src'

$jobs = @(
  @{ Flavor = 'dev';  File = $DevFile;  PackageId = 'io.zinwe.app.dev' },
  @{ Flavor = 'prod'; File = $ProdFile; PackageId = 'io.zinwe.app' }
) | Where-Object { $Flavor -eq 'both' -or $_.Flavor -eq $Flavor }

foreach ($job in $jobs) {
  $source = Join-Path $VaultDir $job.File
  if (-not (Test-Path $source)) {
    throw "Not found: $source. Pass -DevFile / -ProdFile with the vault's file name."
  }

  # Make sure the file is for this flavour's package, without printing it.
  $json = Get-Content -Raw -Path $source | ConvertFrom-Json
  $ids = @($json.client | ForEach-Object { $_.client_info.android_client_info.package_name })
  if ($ids -notcontains $job.PackageId) {
    throw "$($job.File) has no Android client for $($job.PackageId). Wrong file for '$($job.Flavor)'?"
  }

  $targetDir = Join-Path $flavourDir $job.Flavor
  New-Item -ItemType Directory -Force -Path $targetDir | Out-Null
  $target = Join-Path $targetDir 'google-services.json'

  & git -C $repo check-ignore -q -- $target
  if ($LASTEXITCODE -ne 0) {
    throw "$target is not gitignored. Fix .gitignore before copying secrets."
  }

  Copy-Item -Path $source -Destination $target -Force
  Write-Host "OK  $($job.Flavor): $($job.PackageId) -> app\android\app\src\$($job.Flavor)\google-services.json"
}
