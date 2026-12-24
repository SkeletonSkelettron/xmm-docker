# XMM-Newton analysis on Windows (WSL) or Linux, without Docker

This project sets up the XMM-Newton EPIC workflow in Ubuntu 24.04, either under WSL on Windows or on an ordinary Linux PC: SAS reduction, src/bkg regions, then pn/MOS light curves and spectra. `install.sh` is the same in both cases and installs:

- **HEASoft 6.37.1** (FTOOLS, XSPEC, Tk), compiled from the official source, in `/opt/heasoft`;
- **SAS 22.1** (ESA's Ubuntu 24.04 build) in `/opt/sas`, with ds9, xpa, grace and wcstools from Ubuntu;
- the **calibration files** (CCF, ~2.9 GB) in `~/ccf`;
- **Claude Code** with three skills: `xmm-sas-reduction`, `xmm-regions` and `xmm-epic-spectra`.

The programs (terminals, ds9, the parameter forms, xmgrace plots) open as **normal windows of your desktop**. Under WSL these are Windows windows, through WSLg: copy and paste work with Windows, and the data stays on the fast Linux disk of WSL, where Windows Explorer can still reach it.

## What you need

- One of these, on a 64-bit Intel or AMD processor:
  - **Windows** 11, or Windows 10 with the current WSL from the Microsoft Store (it brings WSLg). A virtual machine works too if nested virtualization is on (in VMware: "Virtualize Intel VT-x/EPT").
  - **Linux:** Ubuntu 24.04 with any desktop (Kubuntu 24.04 and the like too). On other distributions and other Ubuntu versions `install.sh` stops at the start, because SAS 22.1 is built for Ubuntu 24.04.
- About **25 GB** of free disk: the HEASoft build, SAS, the CCF and room for data.
- 8 GB RAM or more. Under WSL, Ubuntu gets half of the PC's memory by default.
- Internet access during installation.

## Install (once)

### On Windows (WSL)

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

### On a Linux PC (Ubuntu 24.04)

In a terminal, as your normal user (not with `sudo`):
```
sudo apt install git
git clone https://github.com/SkeletonSkelettron/xmm-docker ~/xmm-docker
cd ~/xmm-docker
./install.sh
```
If you already use Claude Code on this PC, your `~/.claude/CLAUDE.md` is left alone; copy what you need from `config/CLAUDE.md` into it. Only the three `xmm-*` skills in `~/.claude/skills` are replaced.

The shell settings go into `~/.bashrc`. If your terminal uses another shell, such as zsh, start `bash` in it before you run `claude`.

### What happens during the installation

`install.sh` asks for your Ubuntu password once (for apt and `/opt`). Then it compiles HEASoft, which takes **20-60 minutes**, while SAS and the calibration files download at the same time. If it is interrupted, run `./install.sh` again: finished parts are skipped and downloads continue where they stopped.

**Slow downloads.** The HEASoft source (~920 MB) comes from HEASARC and SAS (~1.5 GB) from ESA, and both servers can be slow. If you already have the files, put them into `~/xmm-docker/downloads` before running `install.sh`, and they are used instead:
- `heasoft-6.37.1src.tar.gz` and `heasoft-6.37.1src.tar.gz.md5`, from https://heasarc.gsfc.nasa.gov/FTP/software/lheasoft/lheasoft6.37.1/;
- `sas_22.1.0-a8f2c2afa-20250304-ubuntu24.04-gcc13.3.0-x86_64.tgz`, from ESA's SAS download page.

From a Windows folder under WSL, for example: `cp /mnt/c/Users/<you>/Downloads/heasoft-6.37.1src.tar.gz* ~/xmm-docker/downloads/`.

## Use

1. Put the ODF `.tar.gz` archives from the XMM archive into **`~/xmm`**. Under WSL, Windows Explorer shows this folder as `\\wsl.localhost\Ubuntu-24.04\home\<you>\xmm`; it is also under "Linux" in Explorer's left pane.
2. Open a new Ubuntu terminal and run:
   ```
   cd ~/xmm
   claude
   ```
3. Ask for the work in your own words, for example "unpack the archives and process them with SAS", "mark the regions", or "make the spectra and light curves". The SAS runner window, ds9, the forms and the plots open as normal windows.

The first time, `claude` asks you to sign in in the browser. Copy and paste:
- the Ubuntu terminal under WSL: select and Ctrl+C, or right-click; paste with Ctrl+V or right-click;
- the terminal of a Linux desktop: Ctrl+Shift+C and Ctrl+Shift+V;
- the xterm windows, on both: selecting copies, and Ctrl+Shift+V or Shift+Insert pastes.

Results appear next to the data in `~/xmm`: event lists, regions `*_src_<obsid>.reg`, spectra `pn_<obsid>.ds` with `.rmf`/`.arf`, the overview page `epic_products.html` and the XSPEC script `xspec_all.xcm`. To open the overview in your browser, run in that folder `explorer.exe epic_products.html` under WSL, or `xdg-open epic_products.html` on a Linux PC.

**Under WSL, keep the data in Linux.** SAS writes many large files, and folders under `/mnt/c` (Windows drives) are many times slower for that. Copy the archives into `~/xmm` instead of working on them in place.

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

- **No windows appear.** Check `echo $DISPLAY`; it must not be empty.
  - WSL: it should print `:0`. Update WSL in PowerShell with `wsl --update`, then `wsl --shutdown` and open Ubuntu again.
  - Linux PC: start `claude` from a terminal on the desktop, not from a text console or a plain `ssh` login.
- **cifbuild cannot find the CCFs.** Run `update-ccf`. ESA's rsync service is down at the time of writing, so the script uses ESA's anonymous SFTP server, as their CCF page describes.
- **The HEASoft build stopped.** `install.sh` prints the end of the log; the full logs are in `~/.cache/xmm-install/logs`. Run it again after fixing the cause.
- **Uninstall:** `sudo rm -rf /opt/heasoft /opt/sas`, `rm -rf ~/ccf ~/.cache/xmm-install`, and delete the `xmm-newton` block from `~/.bashrc`. Your data in `~/xmm` is not touched by any of this. Under WSL, removing the whole Ubuntu with `wsl --unregister Ubuntu-24.04` deletes everything in it, data included.

An earlier version of this project ran everything in Docker with a browser desktop (noVNC). It is kept in the git history under the tag `docker-version`.
