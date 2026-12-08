# XMM-Newton analysis container

You run inside the xmm Docker image (Ubuntu 24.04), usually started on Windows with Docker Desktop. The user sees this Linux desktop in their browser through noVNC. GUI programs you start (xterm, ds9, xmgrace, Tk forms) open on that desktop: `DISPLAY=:1` is already set.

- **Data:** `/data` is a normal Windows folder shared with the host (DATA_DIR in the project's `.env`). The user drops ODF `.tar.gz` archives there and opens the results from Windows.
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
