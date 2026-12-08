# XMM-Newton analysis container

You run inside the xmm Docker image (Ubuntu 24.04), usually started on Windows with Docker Desktop. GUI programs you start (xterm, ds9, xmgrace, Tk forms) open on the user's screen through `DISPLAY`, which is already set. There are two modes:
- **Browser desktop** (default, `DISPLAY=:1`): the user sees a Linux desktop in the browser through noVNC. Text to and from Windows goes through the noVNC Clipboard box.
- **WSLg mode** (`XMM_MODE=wslg`): there is no desktop of its own. Every window is a normal Windows window, and copy and paste work with Windows directly.

- **Data:** `/data` is the user's data folder (DATA_DIR in the project's `.env`), shared with the host. It is a Windows folder, or, when the project runs from Ubuntu in WSL, a folder there that Windows Explorer shows under `\\wsl.localhost\Ubuntu\...`. The user drops ODF `.tar.gz` archives there and opens the results from Windows.
- **Calibration:** `/ccf` (`SAS_CCFPATH`). If it is empty, run `update-ccf`, which needs no input and downloads ~2.9 GB.
- **Software:**
  - HEASoft 6.37.1 in `/opt/heasoft` (alias `heainit`);
  - SAS 22.1 in `/opt/sas/current` (alias `setsas`); `HEADAS` and `XMM_SAS` are set;
  - xspec, ds9, xmgrace/gracebat, wish8.6, gio (trash) and feh (images) all work here.
- **Workflow:** use the skills `xmm-sas-reduction`, `xmm-regions` and `xmm-epic-spectra`. The visible runner window is an `xterm`; `start_runner.sh` finds it by itself.
- **Container differences from the skill notes:** the skills were written on a Fedora host with a distrobox container. Their notes about the ds9 libxml2 shim, the missing XSPEC libraries and kioclient5 do not apply here. XSPEC runs in this image, so `xspec - /data/xspec_all.xcm` works.
- **Showing results:** to show `epic_products.html`, tell the user where it is in their Windows folder (it is in `/data`), so they can open it in their browser. PNGs can also be shown on the desktop with `feh <file>`.

The user's habits, which the skills describe in detail:
- run SAS steps visibly and judge only the end status;
- put the ObsID in every generated file name;
- forms open with no observation ticked, and the user chooses what to run;
- run several observations in parallel;
- show results after each stage;
- clean up only when asked, to the trash, never with `rm`.
