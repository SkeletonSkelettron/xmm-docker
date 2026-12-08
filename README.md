# XMM-Newton analysis desktop for Windows (Docker)

This package is the XMM-Newton EPIC workflow in one container that runs on Windows with Docker Desktop: SAS reduction, src/bkg regions, then pn/MOS light curves and spectra. Inside:

- **HEASoft 6.37.1** (FTOOLS, XSPEC, Tk), compiled from the official source;
- **SAS 22.1** (ESA's Ubuntu 24.04 build), with ds9, xpa, grace and wcstools;
- **Claude Code** with three skills: `xmm-sas-reduction`, `xmm-regions` and `xmm-epic-spectra`;
- a **Linux desktop in your browser** (noVNC). ds9, the parameter forms, xmgrace plots and terminals all appear there.

## What you need

- Windows 10 or 11 (64-bit) with **Docker Desktop** (https://www.docker.com/products/docker-desktop/), using its WSL 2 backend (the default).
- About **20 GB** of free disk: the image is ~12 GB and the calibration files ~3 GB, plus room for your data.
- 8 GB RAM or more. More CPU cores make the build and parallel runs faster.
- Internet access during installation.

## Install (once)

1. Install Docker Desktop and start it (wait for "Engine running").
2. Get this folder onto the PC, e.g. as `C:\xmm-docker`: `git clone https://github.com/SkeletonSkelettron/xmm-docker C:\xmm-docker`, or on GitHub Code → Download ZIP and unpack it, or copy it. Keep its **`downloads`** folder, even if it holds only `README.txt`: the build looks there first, and stops if the folder is missing. The `logs` and `testdata` folders are not needed.
3. Double-click **`install.bat`**. It creates `.env` and the `data` folder, then runs the two long steps **at the same time**:
   - in its own window: the XMM-Newton calibration files (~2.9 GB) download into a Docker volume;
   - in the main window: the image builds. HEASoft and SAS are downloaded and installed automatically, and the HEASoft compile takes **about 20 minutes on a fast PC and up to an hour on a laptop**, once.

   It finishes when both are done and says which one failed, if any. If it is interrupted, run it again: finished build steps are kept and the download continues where it stopped.

**Slow downloads.** The HEASoft source (~920 MB) comes from HEASARC and SAS (~1.5 GB) from ESA. Both servers can be slow, and the build resumes a dropped download by itself. If you already have the files, put them into the **`downloads`** folder before running `install.bat` and they are used instead:
- `heasoft-6.37.1src.tar.gz` and `heasoft-6.37.1src.tar.gz.md5`, from https://heasarc.gsfc.nasa.gov/FTP/software/lheasoft/lheasoft6.37.1/;
- `sas_22.1.0-a8f2c2afa-20250304-ubuntu24.04-gcc13.3.0-x86_64.tgz`, from ESA's SAS download page.

## Use

1. Put your observations, the ODF `.tar.gz` archives from the XMM archive, into the **`data`** folder. To use another folder, set `DATA_DIR` in `.env` first.
2. Double-click **`start.bat`**. The browser opens `http://localhost:6080/vnc.html?autoconnect=1&resize=remote` with the Linux desktop and a terminal in `/data`.
3. In that terminal, type **`claude`** and ask for the work in your own words, for example "unpack the archives and process them with SAS", "mark the regions", or "make the spectra and light curves". Right-click the desktop for a menu with a terminal, Claude Code, ds9, XSPEC and the CCF update.
4. **`stop.bat`** stops everything. Your data, the calibration files and the Claude login are kept.

### Files go both ways

The `data` folder in Windows **is** `/data` inside the container. Nothing has to be copied:
- archives you put there in Explorer are visible inside at once;
- every result appears in the same Windows folder: event lists, regions `*_src_<obsid>.reg`, spectra `pn_<obsid>.ds` with `.rmf`/`.arf`, the overview page `epic_products.html`, and the XSPEC scripts `xspec_all.xcm`.

You can open `epic_products.html` straight from Explorer in your browser.

### Signing in to Claude

The first time you run `claude`, it asks you to sign in. Text moves between Windows and the desktop only through the **Clipboard box** in the noVNC side panel (the small tab on the left edge of the page):

1. Press `c` to copy the login URL, or select it with the mouse. It appears in the noVNC Clipboard box. Copy it from there with Ctrl+C and open it in your Windows browser.
2. Sign in. The browser shows a code with a `#` in the middle. Copy all of it, paste it into the Clipboard box (replacing the old text), and close the box.
3. Click the terminal and paste with **Shift+Insert**, **Ctrl+Shift+V** or the **middle mouse button**. Plain Ctrl+V does not paste in the terminal. Then press Enter.

The login is stored in the `xmm-claude` volume and survives restarts.

Without the browser step: put a token from `claude setup-token` (Pro/Max/Team/Enterprise) into `CLAUDE_CODE_OAUTH_TOKEN`, or an API key into `ANTHROPIC_API_KEY`, in `.env`, and run `start.bat` again.

### XSPEC

XSPEC is in the image. On the desktop, choose menu → XSPEC, then type `@/data/xspec_all.xcm`, or run it from any terminal:

```
heainit; xspec - /data/xspec_all.xcm
```

## Keeping it up to date

- **Calibration files:** menu → "Update calibration files", or `docker compose run --rm xmm update-ccf` in this folder. Only changes are downloaded.
- **Software or skills:** `docker compose build`, then `start.bat`. The skills are refreshed in Claude on every start. To update the Ubuntu packages too, use `docker compose build --pull --no-cache`, which compiles HEASoft again.

## From Ubuntu in WSL: faster disk and normal Windows windows (optional)

SAS writes many large files. Docker Desktop reaches Windows drives (`C:\`, `D:\`) through a translation layer, which is much slower than a Linux disk; in a virtual machine, emproc/epproc of a few observations can take an hour instead of minutes. Running the project from Ubuntu in WSL avoids that. Its **WSLg mode** also drops the browser desktop: the terminal, ds9, the forms and the plots open as normal Windows windows, and copy and paste work with Windows directly.

1. In PowerShell: `wsl --install -d Ubuntu`. Open Ubuntu and choose a user name and password.
2. Docker Desktop → Settings → Resources → **WSL integration** → turn on **Ubuntu** → Apply & restart.
3. In Ubuntu:
   ```
   git clone https://github.com/SkeletonSkelettron/xmm-docker ~/xmm-docker
   cd ~/xmm-docker
   ./start-wslg.sh
   ```
   The image, the calibration files and the Claude login are shared with the Windows install, so nothing is built or downloaded again: WSLg mode takes its own scripts from this folder. On a fresh PC the script builds the image and downloads the calibration files first.
4. The data folder is `~/xmm-docker/data`. In Explorer it is `\\wsl.localhost\Ubuntu\home\<you>\xmm-docker\data` (also under "Linux" in the left pane): put the archives there and open the results there. From Ubuntu, archives in a Windows folder can be copied with `cp /mnt/c/Users/<you>/Downloads/*.tar.gz ~/xmm-docker/data/`.

Running `./start-wslg.sh` again opens one more terminal. `docker compose down` in `~/xmm-docker` stops everything. The browser desktop works from Ubuntu too: `docker compose up -d`.

WSLg mode needs Windows 11, or Windows 10 with the Store version of WSL. It is new: if no window appears, `docker compose logs` shows why.

## Where things are

| inside the container | what | on Windows |
|---|---|---|
| `/data` | observations and all results | the `DATA_DIR` folder (`data` by default) |
| `/ccf` | calibration files (`SAS_CCFPATH`) | Docker volume `xmm-ccf` |
| `/home/xmm/.claude` | Claude login, settings, skills | Docker volume `xmm-claude` |
| `/opt/heasoft`, `/opt/sas/current` | HEASoft, SAS (`heainit`, `setsas`) | inside the image |

## Troubleshooting

- **The browser page doesn't load.** Wait ~10 s after `start.bat` and reload. If port 6080 is taken, set another `VNC_PORT` in `.env`.
- **"/ccf is empty" or cifbuild can't find CCFs.** Run `update-ccf`. ESA's rsync service is down at the time of writing, so the script uses ESA's anonymous SFTP server, as their CCF page describes.
- **The build stopped.** Run `install.bat` again; finished steps are cached. The last lines of the HEASoft logs are printed when its compile fails.
- **See what the container prints:** `docker compose logs`. For a shell inside without the desktop: `docker compose exec xmm bash`.
- **Uninstall:** `docker compose down`, then `docker image rm xmm-analysis:sas22.1-heasoft6.37.1`. To also delete the calibration files and the Claude login, run `docker volume rm xmm-ccf xmm-claude`. Your data folder is never touched.
