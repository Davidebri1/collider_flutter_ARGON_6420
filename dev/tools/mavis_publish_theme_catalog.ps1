# Publish the premium theme market's catalogue to this build's web output, then deploy it.
# mavis (2026-12-10). The catalogue is one entry per theme, with the file that backs it. The app
# reads an id and a video per entry and takes the still from the video's own frame, so nothing
# here is a re-encode, a downscale or a copy: every url is the file as it was published.
#
#   .\mavis_publish_theme_catalog.ps1                      # bake it into build\web and deploy
param(
  [string]$Project = "collider-build-argon-6420",
  [string]$Build = "build\web",
  [string]$Catalog = "dev\tools\mavis-theme-catalog.json"
)
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$catalog = Get-Content (Join-Path $root $Catalog) -Raw
$utf8 = New-Object System.Text.UTF8Encoding($false)

$web = Join-Path $root $Build
New-Item -ItemType Directory -Force -Path (Join-Path $web "api") | Out-Null
[System.IO.File]::WriteAllText((Join-Path $web "api\themes"), $catalog, $utf8)

# The catalogue is an API answer: say so, so a client that reads the type gets JSON.
$headers = "/api/themes`n  Content-Type: application/json; charset=utf-8`n  Cache-Control: public, max-age=300`n"
[System.IO.File]::WriteAllText((Join-Path $web "_headers"), $headers, $utf8)

Write-Output ("catalogue baked: " + (Join-Path $web "api\themes"))
Push-Location $web
try {
  wrangler pages deploy . --project-name $Project --branch main --commit-dirty=true --commit-message "mavis: premium theme market catalogue"
} finally {
  Pop-Location
}
