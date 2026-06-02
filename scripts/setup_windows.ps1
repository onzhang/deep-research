Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$ProjectRoot = Split-Path -Parent $PSScriptRoot
Set-Location $ProjectRoot

Write-Host "Deep Research Agent v2 - Windows setup" -ForegroundColor Cyan

if (-not (Get-Command py -ErrorAction SilentlyContinue)) {
    throw "未找到 py launcher。请先安装 Python 3.10+，并确保 py.exe 在 PATH 中。"
}

if (-not (Test-Path ".venv")) {
    Write-Host "Creating .venv..." -ForegroundColor Green
    py -3.10 -m venv .venv
}

$Python = Join-Path $ProjectRoot ".venv\Scripts\python.exe"

Write-Host "Upgrading pip..." -ForegroundColor Green
& $Python -m pip install --upgrade pip

Write-Host "Installing project dependencies..." -ForegroundColor Green
& $Python -m pip install -e ".[dev]"

if (-not (Test-Path ".env") -and (Test-Path ".env.example")) {
    Copy-Item ".env.example" ".env"
    Write-Host "Created .env from .env.example" -ForegroundColor Green
}

Write-Host "Setup complete." -ForegroundColor Cyan
Write-Host "Activate with: .\.venv\Scripts\Activate.ps1"
