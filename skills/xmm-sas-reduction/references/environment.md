# Environment notes

## Claude inside a container (distrobox / toolbox / podman)

Signs that Claude is in a container: `/run/.containerenv` exists, `$CONTAINER_ID` is set, or `/etc/os-release` differs from what the user describes (e.g. Ubuntu in the box, Fedora on the host).

- Home is shared with the host, but `/usr` is not. So programs installed on the host can be **invisible** to Claude, even when their config is in `~/.config` (e.g. ghostty from a Fedora copr). Check with `command -v`, and offer a terminal that exists in the container.
- Any window Claude opens (terminal, ds9) **runs inside the container**, with the container's libraries.
- `distrobox-host-exec` / `host-spawn` can run things on the host, but that crosses an isolation boundary the user set up on purpose. Don't use them unless the user explicitly agrees.
- Binaries built for the host distro (e.g. a Fedora ds9 in `~/.local/bin`) may lack libraries in the container. Check with `ldd <binary> | grep 'not found'`. A common fix is to install the missing library in the container with the package manager (after asking), or to add a **container-only** compat symlink under `/usr/local/lib/<name>-compat/` and run the program with `LD_LIBRARY_PATH` pointing there. Never touch the shared `~/.local/bin`, because that would change the host too.
- Claude's Bash tool may itself run zsh: arrays start at index 1 there, and unmatched globs are errors. Put real logic in bash scripts and run them with `bash`.

## HEASoft and SAS initialisation

- `heainit` and `setsas` are usually **aliases** in `~/.zshrc` / `~/.bashrc`, e.g. `alias heainit=". $HEADAS/headas-init.sh"` and `alias setsas=". $XMM_SAS/setsas.sh"`. Aliases exist only in interactive shells, so `start_runner.sh` runs `$SHELL -ic "heainit; setsas; ..."`. In a plain script, source the two init files directly instead.
- `SAS_CCFPATH` must point to the valid CCF constituents (e.g. `~/ccf/valid_constituents`). Without it, cifbuild fails.
- SAS brings its own libraries in `$XMM_SAS/libextra` (libstdc++, libgfortran, libpng). The xmm-regions skill uses them to run FTOOLS inside a container that lacks libgfortran.
- After `setsas`, `LD_LIBRARY_PATH` contains SAS's libextra. Programs built elsewhere (ds9) can pick up SAS's older libstdc++ from there and fail, so run them with a clean `LD_LIBRARY_PATH`.

## Terminals

The user who built this workflow prefers a visible terminal for every SAS step. Ghostty was the first choice and Alacritty the working fallback inside the container. `start_runner.sh` sets the title and `-e` for ghostty, alacritty, gnome-terminal and xterm. For others it passes `-e` only.

## Diagnosing a failed task

1. Read the end of `LOGDIR/<obsid>_<task>.log` and find the `** <task>: error (<Code>)` line.
2. Common causes:
   - `SAS_ODF` points to the folder when it should point to `*SUM.SAS` (after odfingest), or the other way round;
   - `SAS_CCF` is missing or stale;
   - `SAS_CCFPATH` is not set;
   - the disk is full.
3. Report the error line and the likely cause to the user, and ask before re-running anything.
