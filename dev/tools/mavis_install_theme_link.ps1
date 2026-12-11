# Install the market's catalogue link into this build, then deploy it. mavis (2026-12-10).
#
# The catalogue is not in this build. It is one object in the collider-themes R2 bucket:
#
#   app -> GET /api/themes on this origin
#      -> this build's link (web/functions/api/themes.js)
#      -> the catalog.json object in the collider-themes R2 bucket
#
# Publishing new wallpapers is an upload into the bucket, not a change to any build.
#
#   .\mavis_install_theme_link.ps1
param(
  [string]$Project = "collider-build-argon-6420",
  [string]$Build = "build\web"
)
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)

# The link, straight from the repo's web/ source.
$src = Join-Path $root "web\functions\api\themes.js"
$dst = Join-Path (Join-Path $root $Build) "functions\api\themes.js"
New-Item -ItemType Directory -Force -Path (Split-Path $dst) | Out-Null
Copy-Item $src $dst -Force
Write-Output ("catalogue link installed: " + $dst)

# The build must not carry a catalogue of its own. Say so if an old copy is still in there.
foreach ($stale in @("api\themes", "_headers")) {
  $p = Join-Path (Join-Path $root $Build) $stale
  if (Test-Path $p) { Write-Output ("WARNING: a catalogue copy is still in the build: " + $p) }
}

$web = Join-Path $root $Build
Push-Location $web
try {
  wrangler pages deploy . --project-name $Project --branch main --commit-dirty=true --commit-message "mavis: the catalogue lives in the bucket, not in the build"
} finally {
  Pop-Location
}
