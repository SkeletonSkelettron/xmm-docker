# Region analysis reference

## Contents
- Output columns: analyze_regions.sh, coverage.sh, auto_regions.sh
- Worked example: the pattern for RX J0420.0-5022
- ds9 won't start (container / libraries)
- FTOOLS won't start

## Output columns

Events used everywhere: `FLAG==0`, `PI` 200–10000, `PATTERN<=4` (pn) / `<=12` (MOS), X/Y not NULL. One physical pixel is 0.05″.

**analyze_regions.sh** (one row per src/bkg pair)

| column | meaning |
|---|---|
| mode | SUBMODE: `PrimeFullWindow`, `PrimeSmallWindow` (pn SW), `PrimePartialW2` (MOS small window) |
| src_ccd, bkg_ccd, *_frac, bkg_nccd | CCD holding most events of each circle, that fraction, number of CCDs in bkg |
| src_r_as, bkg_r_as, r_ratio | radii (″) and bkg/src ratio |
| dist_as, dist_over_srcr | centre distance (″) and in src radii |
| pa_deg | sky position angle of bkg from src (east of north) |
| offax_src_am, offax_bkg_am | off-axis angle from the boresight (′) |
| src_cnt, bkg_cnt | counts in the circles |
| bkg_dens_ratio | bkg density / CCD typical density (rough; unreliable in small windows) |
| hot_fap, hot_ncell | false-alarm probability of the brightest 10″ cell in bkg (Poisson, × cells); number of cells |
| src_cen_off_as | offset of the event centroid from the src circle centre |
| d_rawx, d_rawy | mean RAWX/RAWY of the bkg events minus those of the src events, in pixels. For pn, `d_rawy` should be near 0 and `d_rawx` larger than both radii; for MOS they have no meaning for the choice |

**coverage.sh**: `cov_frac` is the fraction of the circle on the active box of its CCD (CCD or readout window, from a linear sky→DET fit to that CCD's events). `min_edge_dist_as` is the distance from the centre to the nearest box edge.

**auto_regions.sh**: `src_off_as` and `bkg_off_as` are the distances between automatic and hand-made centres. `dens_*` are bkg densities in cts/arcmin². `net_user` is the user's src with the user's bkg, `net_usrc_abkg` the user's src with the automatic bkg, and `net_auto` everything automatic. `bkg_p` is the Poisson p of the chosen bkg against the typical level, `bkg_fap` its hot-spot FAP, and `n_cand` the number of geometrically valid candidates. `d_rawx` and `d_rawy` are the offsets of the pn bkg centre from the src in pixels (`-` for MOS). An unusual `n_cand` means the active box came out wrong; check for NULL X/Y events first.

## Worked example: RX J0420.0-5022

These are the hand-made regions. For pn, `auto_regions.sh` keeps their radii but no longer their direction: since 2026-12-24 the pn bkg goes to the RAWY of the src (SKILL.md, section 5).

The data were 19 ObsIDs and 58 hand-made pairs. The groups were Full Frame (2002–2003, 2019) and Small Window (2010–2011).

| group | n | src r | bkg r | bkg/src | centre distance | gap between edges |
|---|---|---|---|---|---|---|
| FF pn | 5 | 21″ (20–22) | 39″ (35–45) | 1.9 | 140″ (129–160) | 78″ |
| FF MOS | 10 | 17″ (16–27) | 40″ (32–57) | 2.1 | 160″ (105–201) | 102″ |
| SW pn | 14 | 13″ (11–16) | 25″ (22–30) | 1.9 | 76″ (61–112) | 35″ |
| SW MOS | 29 | 12″ (9.5–16) | 20″ (15–23) | 1.7 | 48″ (36–62) | 15″ |

- Every bkg was on the src CCD (pn CCD 4, MOS CCD 1), and ≥99.8% of every circle was on the active area.
- No bkg had a significant hot spot. The lowest FAP was 0.005.
- The bkg radius was about 2 × the src radius. The distance was about 7 src radii in FF, about 6 in pn SW and about 4 in MOS SW, where the 1.8′ window limits it.
- Direction in the detector frame (`PA − PA_PNT`):
  - MOS SW: 28/29 bkg circles sit in a window corner (≈315°, sometimes 45°/135°), 0–16″ from the window edge. That means as far from the source as the window allows.
  - FF pn: 277–296°, along CCD 4 and away from the nearby chip edge (the source sits about 40″ from it).
  - FF MOS: no preferred direction.
- 8 src circles had a radius of exactly 16.0″. That's ds9's default circle (20 image pixels at bin 16), never resized.
- One observation (0651471301) flares strongly: the bkg is about 5× higher and spatially uneven, so the bkg position changes the net counts by up to 14%. Recheck after GTI filtering.

## ds9 won't start

`rc=127` from ds9, or an immediate exit: run `ldd $(command -v ds9) | grep 'not found'`.
- **Inside a container** (distrobox), a host-built ds9 may miss e.g. `libtommath.so.1` (install `libtommath1` in the container, after asking) or `libxml2.so.2`. On Ubuntu 26.04 only `libxml2.so.16` exists. All libxml2 symbols that ds9 uses still exist there, without symbol versions, so a container-only shim works: `sudo mkdir -p /usr/local/lib/ds9-compat && sudo ln -s /usr/lib/x86_64-linux-gnu/libxml2.so.16 /usr/local/lib/ds9-compat/libxml2.so.2`. The ds9 scripts pick that folder up automatically. Never put shims in a shared `~/.local/bin` or `~/lib`.
- Run ds9 with a **clean** `LD_LIBRARY_PATH`. After `setsas`, SAS's libextra (older libstdc++) can break it. The scripts already do this.

## FTOOLS won't start

- `libgfortran.so.5: cannot open shared object file`: put `$XMM_SAS/libextra` on `LD_LIBRARY_PATH` (`ftenv.sh` does it when `XMM_SAS` is set).
- `ERROR: No such device or address` / parameter prompts: FTOOLS want a terminal. `ftenv.sh` sets a writable `PFILES`, `HEADASNOQUERY=` and `HEADASPROMPT=/dev/null`, and every call reads stdin from `/dev/null`.
- There may be no numpy/astropy. The scripts use `ftlist` + `awk` (mawk-compatible: no `asort`, no `**`) on purpose.
