# Installs the XMM-Newton analysis desktop on Windows (Docker Desktop): creates .env and the data folder, then
# builds the image (HEASoft compiles from source, 20-60 min once) while the calibration files (~2.9 GB) download
# into the xmm-ccf volume in a second window. Safe to run again: finished build steps are cached, and the
# download continues where it stopped.
$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot

function Fail($msg) { Write-Host "`n$msg" -ForegroundColor Red; exit 1 }

if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
    Fail "Docker is not installed. Install Docker Desktop (https://www.docker.com/products/docker-desktop/), start it, and run install.bat again."
}
cmd /c "docker info >nul 2>&1"    # via cmd: Windows PowerShell 5.1 with "Stop" turns any docker stderr line (WSL warnings) into a crash
if ($LASTEXITCODE -ne 0) { Fail "Docker Desktop is not running. Start it, wait until it says 'Engine running', and run install.bat again." }

if (-not (Test-Path .env)) { Copy-Item .env.example .env; Write-Host "created .env (edit DATA_DIR there to use another data folder)" }
$data = (Get-Content .env | Where-Object { $_ -match '^DATA_DIR=' }) -replace '^DATA_DIR=', ''
if (-not $data) { $data = "./data" }
if (-not $data.StartsWith("\\")) { New-Item -ItemType Directory -Force -Path $data | Out-Null }

# The two long steps run at the same time: the calibration download needs the network, the compile the CPU.
Write-Host "`n[1/3] Getting the Ubuntu base image..." -ForegroundColor Cyan
docker pull ubuntu:24.04
if ($LASTEXITCODE -ne 0) { Fail "Could not download the Ubuntu base image. Check the internet connection and run install.bat again." }

Write-Host "`n[2/3] Calibration files (~2.9 GB): downloading in a separate window, at the same time as the build." -ForegroundColor Cyan
# cmd keeps that window open after a failure so its message can be read, and passes its exit code back here
$ccf = Start-Process -FilePath cmd.exe -WorkingDirectory $PSScriptRoot -PassThru `
    -ArgumentList '/c title XMM calibration download & docker compose run --rm ccf || (echo. & echo The calibration download stopped. & pause & exit /b 1)'
$null = $ccf.Handle    # keeps the exit code readable after the window has closed

Write-Host "`n[3/3] Building the image (HEASoft + SAS + ds9 + Claude Code). The first time this takes 20-60 minutes..." -ForegroundColor Cyan
docker compose build
$buildRc = $LASTEXITCODE
if ($buildRc -ne 0) { Write-Host "`nThe image build failed; see the messages above." -ForegroundColor Red }

if (-not $ccf.HasExited) { Write-Host "`nWaiting for the calibration download window to finish..." -ForegroundColor Cyan }
$ccf.WaitForExit()
$ccfRc = $ccf.ExitCode

if ($buildRc -ne 0) { Fail "Run install.bat again to continue the build: finished steps are kept." }
if ($ccfRc -ne 0) { Fail "The image is built, but the calibration download stopped. Run install.bat again: the build is skipped (cached) and the download continues." }

Write-Host "`nDone. Put your observations (ODF .tar.gz archives) into: $data" -ForegroundColor Green
Write-Host "Then run start.bat to open the desktop in your browser." -ForegroundColor Green
