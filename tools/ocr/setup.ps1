# tools\ocr\setup.ps1 - creates the checker's OCR environment beside this script (tools\ocr\venv): a Python venv with the
# pinned packages of requirements.txt (RapidOCR 3.9.2 on onnxruntime 1.30.0), then one RapidOCR start so its three model files
# (PP-OCRv6 det/rec small, the mobile direction classifier; ~31 MB, fetched by RapidOCR itself on its first start) lie in the
# venv. The venv is not in git (.gitignore); run this once per checkout (dev, prod), and again after requirements.txt changes.
# Usage: pwsh -NoProfile -File tools\ocr\setup.ps1 [-Python <python.exe>]   (default: 'python' on the PATH, 3.14 measured)
param([string]$Python = 'python')
$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot
$venv = Join-Path $here 'venv'
if (-not (Test-Path -LiteralPath (Join-Path $venv 'Scripts\python.exe'))) {
    & $Python -m venv $venv
    if ($LASTEXITCODE -ne 0) { throw "venv creation failed (exit $LASTEXITCODE)" }
}
$py = Join-Path $venv 'Scripts\python.exe'
& $py -m pip install --disable-pip-version-check -q -r (Join-Path $here 'requirements.txt')
if ($LASTEXITCODE -ne 0) { throw "pip install failed (exit $LASTEXITCODE)" }
& $py -c "from rapidocr import RapidOCR; RapidOCR(params={'Global.log_level': 'critical'}); print('rapidocr models ready')"
if ($LASTEXITCODE -ne 0) { throw "RapidOCR start failed (exit $LASTEXITCODE)" }
