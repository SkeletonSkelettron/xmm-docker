#!/usr/bin/env bash
# WSLg mode: run this from Ubuntu in WSL (Docker Desktop: Settings > Resources > WSL integration > Ubuntu).
# Starts the XMM container without the browser desktop: its windows open as normal Windows windows.
# If it is already running in WSLg mode, this opens one more terminal. Stop it with:  docker compose down
set -e
cd "$(dirname "$0")"
compose=(docker compose -f docker-compose.yml -f docker-compose.wslg.yml)
image=xmm-analysis:sas22.1-heasoft6.37.1

if [ ! -S /tmp/.X11-unix/X0 ] && [ ! -d /mnt/wslg ]; then
    echo "WSLg was not found. Run this in Ubuntu under WSL on Windows 11 (or Windows 10 with the Store version of WSL)." >&2
    exit 1
fi
if ! docker info > /dev/null 2>&1; then
    echo "Docker is not reachable. Start Docker Desktop and turn on Settings > Resources > WSL integration > Ubuntu." >&2
    exit 1
fi
[ -f .env ] || cp .env.example .env
mkdir -p data

# already running in WSLg mode: just open another terminal
if [ "$(docker inspect -f '{{.State.Running}} {{.Config.Env}}' xmm 2>/dev/null | grep -c 'true.*XMM_MODE=wslg')" = 1 ]; then
    docker exec -d xmm xmm-terminal
    echo "Opened another XMM terminal."
    exit 0
fi
# the browser-desktop container (from start.bat or another folder) has the same name: replace it
if docker inspect xmm > /dev/null 2>&1; then
    echo "Stopping the browser-desktop container first (data, calibration files and the Claude login are kept)."
    docker rm -f xmm > /dev/null
fi

# the image, the first time only (WSLg mode takes its own scripts from this folder, so an older image is fine)
if ! docker image inspect "$image" > /dev/null 2>&1; then
    echo "Building the image (HEASoft compiles from source: 20-60 min, once)..."
    "${compose[@]}" build
fi
# the calibration files, the first time only
if ! docker volume inspect xmm-ccf > /dev/null 2>&1; then
    echo "Downloading the calibration files (~2.9 GB) into the xmm-ccf volume..."
    "${compose[@]}" run --rm ccf
fi

"${compose[@]}" up -d
echo "Started. The XMM terminal opens as a Windows window in a few seconds."
echo "Data folder in Windows Explorer: \\\\wsl.localhost\\${WSL_DISTRO_NAME:-Ubuntu}$(pwd | tr / '\\')\\data"
echo "Stop with: docker compose down"
