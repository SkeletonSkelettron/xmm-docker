# XMM-Newton analysis on Windows (WSL), without Docker

This project sets up the XMM-Newton EPIC workflow in Ubuntu under WSL: SAS reduction, src/bkg regions, then pn/MOS light curves and spectra. It also works on a Linux PC with Ubuntu 24.04. `install.sh` installs:

- **HEASoft 6.37.1** (FTOOLS, XSPEC, Tk), compiled from the official source, in `/opt/heasoft`;
- **SAS 22.1** (ESA's Ubuntu 24.04 build) in `/opt/sas`, with ds9, xpa, grace and wcstools from Ubuntu;
- the **calibration files** (CCF, ~2.9 GB) in `~/ccf`;
- **Claude Code** with three skills: `xmm-sas-reduction`, `xmm-regions` and `xmm-epic-spectra`.

Windows of these programs (terminals, ds9, the parameter forms, xmgrace plots) open as **normal Windows windows** through WSLg, and copy and paste work with Windows. Data stays on the fast Linux disk of WSL, and Windows Explorer can still reach it.

## What you need

- Windows 11, or Windows 10 with the current WSL from the Microsoft Store (it brings WSLg). A virtual machine works too if nested virtualization is on (in VMware: "Virtualize Intel VT-x/EPT").
- About **25 GB** of free disk: the HEASoft build, SAS, the CCF and room for data.
- 8 GB RAM or more. WSL gets half of the PC's memory by default.
- Internet access during installation.

## Install (once)

1. In **PowerShell**, install Ubuntu 24.04. Name the version exactly, because SAS 22.1 is built for 24.04:
   ```
   wsl --install -d Ubuntu-24.04
   ```
   Restart Windows if asked. Open "Ubuntu 24.04" from the Start menu and choose a user name and password.
2. In the **Ubuntu** terminal:
   ```
   git clone https://github.com/SkeletonSkelettron/xmm-docker ~/xmm-docker
   cd ~/xmm-docker
   ./install.sh
   ```
   It asks for your Ubuntu password once (for apt and `/opt`). Then it compiles HEASoft, which takes **20-60 minutes**, while SAS and the calibration files download at the same time. If it is interrupted, run `./install.sh` again: finished parts are skipped and downloads continue where they stopped.

**Slow downloads.** The HEASoft source (~920 MB) comes from HEASARC and SAS (~1.5 GB) from ESA, and both servers can be slow. If you already have the files, put them into `~/xmm-docker/downloads` before running `install.sh`, and they are used instead:
- `heasoft-6.37.1src.tar.gz` and `heasoft-6.37.1src.tar.gz.md5`, from https://heasarc.gsfc.nasa.gov/FTP/software/lheasoft/lheasoft6.37.1/;
- `sas_22.1.0-a8f2c2afa-20250304-ubuntu24.04-gcc13.3.0-x86_64.tgz`, from ESA's SAS download page.

From a Windows folder, for example: `cp /mnt/c/Users/<you>/Downloads/heasoft-6.37.1src.tar.gz* ~/xmm-docker/downloads/`.

## Use

1. Put the ODF `.tar.gz` archives from the XMM archive into **`~/xmm`**. In Windows Explorer this folder is `\\wsl.localhost\Ubuntu-24.04\home\<you>\xmm`; it is also under "Linux" in Explorer's left pane.
2. Open the Ubuntu terminal and run:
   ```
   cd ~/xmm
   claude
   ```
3. Ask for the work in your own words, for example "unpack the archives and process them with SAS", "mark the regions", or "make the spectra and light curves". The SAS runner window, ds9, the forms and the plots open as Windows windows.

The first time, `claude` asks you to sign in in the browser. Copy and paste work normally in the Ubuntu terminal (select and Ctrl+C, or right-click; paste with Ctrl+V or right-click). In the xterm windows, selecting copies, and Ctrl+Shift+V or Shift+Insert pastes.

Results appear next to the data in `~/xmm`: event lists, regions `*_src_<obsid>.reg`, spectra `pn_<obsid>.ds` with `.rmf`/`.arf`, the overview page `epic_products.html` and the XSPEC script `xspec_all.xcm`. `explorer.exe epic_products.html`, run in that folder, opens the overview in your Windows browser.

**Keep the data in Linux.** SAS writes many large files, and folders under `/mnt/c` (Windows drives) are many times slower for that. Copy the archives into `~/xmm` instead of working on them in place.

### XSPEC

```
heainit; xspec - ~/xmm/xspec_all.xcm
```

## Keeping it up to date

- **Calibration files:** `update-ccf`. Only changes are downloaded.
- **Skills and settings:** `cd ~/xmm-docker && git pull && ./install.sh`. HEASoft and SAS are skipped when they are already installed.

## Where things are

| path | what |
|---|---|
| `~/xmm` | observations and all results (`$XMM_DATA`) |
| `~/ccf` | calibration files (`$SAS_CCFPATH`) |
| `/opt/heasoft`, `/opt/sas/current` | HEASoft and SAS (`heainit`, `setsas`) |
| `~/.claude` | Claude login, settings, skills |
| `~/.bashrc` | the settings block between the `xmm-newton` markers |
| `~/.cache/xmm-install/logs` | install logs |

## Troubleshooting

- **No windows appear.** Check `echo $DISPLAY` (it should print `:0`) and update WSL in PowerShell with `wsl --update`, then `wsl --shutdown` and open Ubuntu again.
- **cifbuild cannot find the CCFs.** Run `update-ccf`. ESA's rsync service is down at the time of writing, so the script uses ESA's anonymous SFTP server, as their CCF page describes.
- **The HEASoft build stopped.** `install.sh` prints the end of the log; the full logs are in `~/.cache/xmm-install/logs`. Run it again after fixing the cause.
- **Uninstall:** `sudo rm -rf /opt/heasoft /opt/sas`, `rm -rf ~/ccf ~/.cache/xmm-install`, and delete the `xmm-newton` block from `~/.bashrc`. Your data in `~/xmm` is not touched by any of this. Removing the whole Ubuntu with `wsl --unregister Ubuntu-24.04` deletes everything in it, data included.

An earlier version of this project ran everything in Docker with a browser desktop (noVNC). It is kept in the git history under the tag `docker-version`.
