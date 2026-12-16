# RentSaathi image-AI smoke test (read-only).
# Usage (PowerShell, from the repo root):
#   .\scripts\ai-smoke-test.ps1
#   .\scripts\ai-smoke-test.ps1 -ServiceUrl http://127.0.0.1:8000 -ImageBaseUrl http://127.0.0.1:8765
#
# /analyze-listing needs public http(s) URLs. In a second terminal serve the repo read-only:
#   python -m http.server 8765 --directory .
# The script only reads the owner's existing test split. It never writes or retrains anything.

param(
  [string]$ServiceUrl = "http://127.0.0.1:8000",
  [string]$ApiKey = $env:AI_API_KEY,
  [string]$DatasetRoot = (Join-Path $PSScriptRoot "..\dataset\test"),
  [string]$ImageBaseUrl = "http://127.0.0.1:8765"
)

$ErrorActionPreference = "Stop"
if (-not $ApiKey) { $ApiKey = "dev-local-key" }
$headers = @{ "X-API-KEY" = $ApiKey }

Write-Host "== Health ==" -ForegroundColor Cyan
$health = Invoke-RestMethod -Method Get -Uri "$ServiceUrl/health"
$health | ConvertTo-Json -Depth 6

if ($health.warning) {
  Write-Host "WARNING: $($health.warning)" -ForegroundColor Yellow
}

$files = Get-ChildItem -Path $DatasetRoot -Recurse -File |
  Where-Object { $_.Extension -match '^\.(jpg|jpeg|png|webp)$' } |
  Select-Object -First 4

if (-not $files) {
  Write-Host "No images found under $DatasetRoot. Check the path." -ForegroundColor Red
  exit 1
}

$root = (Resolve-Path (Join-Path $DatasetRoot "..\..")).Path
$urls = @()
Write-Host "`n== /analyze-image (base64 upload, nothing stored) ==" -ForegroundColor Cyan
foreach ($file in $files) {
  $base64 = [Convert]::ToBase64String([IO.File]::ReadAllBytes($file.FullName))
  $body = @{ imageBase64 = $base64 } | ConvertTo-Json -Compress
  $result = Invoke-RestMethod -Method Post -Uri "$ServiceUrl/analyze-image" -Headers $headers -ContentType "application/json" -Body $body
  $confidence = if ($null -ne $result.stockOrReusedProb) { "{0:P1}" -f $result.stockOrReusedProb } else { "n/a (bootstrap)" }
  Write-Host ("{0,-40} -> {1,-14} stock/reused={2}" -f $file.Name, $result.label, $confidence)
  foreach ($reason in $result.reasons) { Write-Host "    - $reason" }

  $relative = $file.FullName.Substring($root.Length + 1) -replace '\\', '/'
  $urls += "$ImageBaseUrl/$relative"
}

Write-Host "`n== /analyze-listing (URLs, read-only) ==" -ForegroundColor Cyan
Write-Host "Using $ImageBaseUrl. Start 'python -m http.server 8765 --directory .' if this fails." -ForegroundColor DarkGray
$listingBody = @{
  listingId = "smoke-" + (Get-Date -Format "yyyyMMddHHmmss")
  imageUrls = $urls
  metadata = @{
    price = 18000
    areaSqft = 400
    imageCount = $urls.Count
    descriptionLength = 320
    ownerPostingFrequency = 1
    roomType = "single"
    city = "Gujrat"
  }
} | ConvertTo-Json -Depth 6

try {
  $listing = Invoke-RestMethod -Method Post -Uri "$ServiceUrl/analyze-listing" -Headers $headers -ContentType "application/json" -Body $listingBody
  Write-Host ("Overall: {0} ({1}/100), mode={2}, model={3}" -f $listing.fraudLabel, $listing.fraudScore, $listing.mode, $listing.modelVersion)
  foreach ($image in $listing.images) {
    Write-Host ("  {0} -> {1}" -f $image.url, $image.label)
  }
  foreach ($reason in $listing.reasons) { Write-Host "  - $reason" }
} catch {
  Write-Host "analyze-listing failed: $($_.Exception.Message)" -ForegroundColor Yellow
  Write-Host "Tip: run 'python -m http.server 8765 --directory .' in another terminal, then retry." -ForegroundColor Yellow
}

Write-Host "`nDone. No files were written." -ForegroundColor Green
