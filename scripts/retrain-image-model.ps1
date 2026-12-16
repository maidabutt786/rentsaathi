# RentSaathi - retrain the image model on the EXISTING dataset
#
# This script NEVER touches the existing model folder. It writes new weights and
# metrics into a NEW folder: ai-service/models/retrained_<yyyyMMdd-HHmm>/
#
# Run it on the owner's Windows laptop from the repository root:
#   powershell -ExecutionPolicy Bypass -File scripts\retrain-image-model.ps1
#
# Optional parameters:
#   -Epochs 12            number of epochs (default 12)
#   -Backbone efficientnet_b0   or resnet18 / resnet50
#   -DataDir .\dataset    dataset root (train/ val/ test/)
#
# Requirements (once):
#   py -3 -m venv .venv
#   .\.venv\Scripts\Activate.ps1
#   pip install -r ai-service\requirements.txt --extra-index-url https://download.pytorch.org/whl/cpu

param(
    [int]$Epochs = 12,
    [string]$Backbone = "efficientnet_b0",
    [string]$DataDir = ".\dataset"
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

$aiDir = Join-Path $root "ai-service"
$dataPath = (Resolve-Path $DataDir).Path
$stamp = Get-Date -Format "yyyyMMdd-HHmm"
$outDir = Join-Path $aiDir "models\retrained_$stamp"

Write-Host "RentSaathi image model retraining" -ForegroundColor Cyan
Write-Host "  dataset : $dataPath"
Write-Host "  output  : $outDir (existing models are NOT changed)"
Write-Host "  backbone: $Backbone, epochs: $Epochs"

if (-not (Test-Path (Join-Path $dataPath "train\genuine"))) {
    throw "Dataset not found at $dataPath. Expected train\genuine and train\stock_or_reused."
}

New-Item -ItemType Directory -Force -Path $outDir | Out-Null

Push-Location $aiDir
try {
    python train.py --data-dir $dataPath --model-dir $outDir --backbone $Backbone --epochs $Epochs
    if ($LASTEXITCODE -ne 0) { throw "train.py failed with exit code $LASTEXITCODE" }
} finally {
    Pop-Location
}

Write-Host ""
Write-Host "Done. New files:" -ForegroundColor Green
Get-ChildItem $outDir | ForEach-Object { Write-Host ("  " + $_.Name + "  (" + $_.Length + " bytes)") }

Write-Host ""
Write-Host "To USE the new weights, copy them into the live model folder (this replaces only the live weights):" -ForegroundColor Yellow
Write-Host "  Copy-Item '$outDir\image_cnn.pt'        'ai-service\models\image_cnn.pt' -Force"
Write-Host "  Copy-Item '$outDir\image_cnn_meta.json' 'ai-service\models\image_cnn_meta.json' -Force"
Write-Host "Then restart the AI service (uvicorn) and check GET /health shows mode 'trained'."
Write-Host ""
Write-Host "Optional: regenerate reports/metrics.json (only if you want fresh numbers):"
Write-Host "  cd ai-service; python evaluate.py --model-dir '$outDir'"
