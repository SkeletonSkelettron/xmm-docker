# Starts the XMM-Newton analysis desktop and opens it in the browser.
$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot
cmd /c "docker info >nul 2>&1"    # via cmd: Windows PowerShell 5.1 with "Stop" turns any docker stderr line (WSL warnings) into a crash
if ($LASTEXITCODE -ne 0) { Write-Host "Docker Desktop is not running. Start it and try again." -ForegroundColor Red; exit 1 }
docker compose up -d
if ($LASTEXITCODE -ne 0) { Write-Host "Could not start the container; run install.bat first." -ForegroundColor Red; exit 1 }
$port = (Get-Content .env -ErrorAction SilentlyContinue | Where-Object { $_ -match '^VNC_PORT=' }) -replace '^VNC_PORT=', ''
if (-not $port) { $port = "6080" }
$url = "http://localhost:$port/vnc.html?autoconnect=1&resize=remote"
Start-Sleep -Seconds 3
Start-Process $url
Write-Host "Desktop: $url  (stop it with stop.bat; your data and settings are kept)" -ForegroundColor Green
