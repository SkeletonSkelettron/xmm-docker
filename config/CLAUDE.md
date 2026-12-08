# XMM-Newton analysis on Ubuntu (WSL)

You run in Ubuntu 24.04, usually under WSL on Windows, set up by the xmm `install.sh` (github.com/SkeletonSkelettron/xmm-docker). GUI programs you start (xterm, ds9, xmgrace, Tk forms) open as normal Windows windows through WSLg; WSL sets `DISPLAY`.

- **Data:** the observations are in `~/xmm` (`$XMM_DATA`) unless the user says otherwise. Windows Explorer shows it as `\\wsl.localhost\<distro>\home\<user>\xmm` (`$WSL_DISTRO_NAME` is the distro). Paths under `/mnt/c`, `/mnt/d` are Windows drives: SAS is very slow there, so unpack and process in the Linux home and suggest moving data there.
- **Calibration:** `$SAS_CCFPATH` (`~/ccf`). `update-ccf` downloads or refreshes it and needs no input.
- **Software:**
  - HEASoft 6.37.1 in `/opt/heasoft` (alias `heainit`);
  - SAS 22.1 in `/opt/sas/current` (alias `setsas`); `HEADAS` and `XMM_SAS` are set in `~/.bashrc`;
  - xspec, ds9, xmgrace/gracebat, wish8.6, gio (trash) and feh (images) all work here.
- **Workflow:** use the skills `xmm-sas-reduction`, `xmm-regions` and `xmm-epic-spectra`. The visible runner window is an `xterm` (or konsole and the like, if the user installed one); `start_runner.sh` finds it by itself.
- **Differences from the skill notes:** the skills were written on a Fedora host with a distrobox container. Their notes about distrobox, the ds9 libxml2 shim, the missing XSPEC libraries and kioclient5 do not apply here. XSPEC works, so `xspec - xspec_all.xcm` runs.
- **Showing results:** `explorer.exe epic_products.html`, run in its folder, opens the page in the Windows browser; also give the user the Explorer path. PNGs can be shown with `feh <file>`.
- **Copy and paste:** the Ubuntu terminal is a Windows terminal, so Ctrl+C / Ctrl+V (or right-click) work there. In xterm windows: select to copy, Ctrl+Shift+V or Shift+Insert to paste.

The user's habits, which the skills describe in detail:
- run SAS steps visibly and judge only the end status;
- put the ObsID in every generated file name;
- forms open with no observation ticked, and the user chooses what to run;
- run several observations in parallel;
- show results after each stage;
- clean up only when asked, to the trash, never with `rm`.
