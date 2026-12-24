# Form parameters and environment

## Contents
- Placeholders
- Common keys
- THRESHOLD=auto
- LC_TIMEBIN=auto
- Pile-up check
- Per-instrument keys: defaults for pn, MOS1, MOS2, and SAS's own defaults
- The config file
- Product names
- Environment: Tk, xmgrace, gracebat

## Placeholders

`epic_spec.sh` replaces these literally, with no shell evaluation, in expressions and region file names:

| placeholder | becomes |
|---|---|
| `$OBSID` | the folder name, i.e. the ObsID |
| `$PREFIX` | `pn`, `mos1`, `mos2`, or `mos1u`/`mos2u` for the unscheduled exposure |
| `$SRCREG`, `$BKGREG` | `((X,Y) in circle(x,y,r))` from the first `circle(` line of the src/bkg region file |
| `$EBAND` | the tab's energy band |
| `$LC_EBAND` | the light-curve band; `$EBAND` typed there means the same band |
| `$THRESHOLD` | the tab's GTI threshold, or with `auto` the value chosen for that exposure |

Region files default to `$PREFIX_src_$OBSID.reg` / `$PREFIX_bkg_$OBSID.reg`. The GTI file inside FILTER_EXPR is `gti($PREFIX_bkggti_$OBSID.fits,TIME)`.

## Common keys

| key | default | meaning |
|---|---|---|
| `TARGET` | empty | only logged |
| `JOBS` | min(8, CPUs−2) | folders processed at the same time |
| `INSTRUMENTS` | `pn mos1 mos2` | which tabs run |
| `FOLDERS` | (none ticked) | written on Run, never restored on open |

## THRESHOLD=auto

`auto_threshold.sh RATEFILE TIMEBIN` runs for each exposure on its own `<prefix>_bkgrate_<obsid>.fits`:
1. `bkgoptrate` (SAS) gives the cut with the best signal-to-noise for a constant source.
2. The cut is never below quiet level + 3σ (Poisson, one time bin). The quiet level is the mean rate of the bins `bkgoptrate` keeps. This matters only where a bin has a few counts, i.e. pn Small Window (~2 counts per 100 s): there `bkgoptrate` alone cut up to 14% of a flare-free exposure.

ESA's thread on background filtering calls 0.4 (pn) and 0.35 (MOS) reference values for a standard observation and says the value differs per data set. They also assume `PATTERN==0` in the rate curve. The user's pn script uses `PATTERN<=4` and spmos1.sas `PATTERN<=12`, which roughly doubles the rate, so those numbers cut much more there. `auto` follows whatever curve it is given.

The value used is in `<prefix>_threshold_<obsid>.txt` (`VALUE auto` or `VALUE manual`), and `show_products.sh` reads it from there. Checked on the 59 exposures of RX J0420 (2026-12-24, curves only, nothing rerun): `auto` kept 96-100% of the flare-free exposures and 21-67% of the strongly flaring ones (0651470201, 0651470301, 0651471001, 0651471301).

## LC_TIMEBIN=auto

`epic_spec.sh` makes count curves of the src and bkg circles with the tab's light-curve expressions, and `auto_timebin.sh` turns them into the bin:
1. net counts = src counts − bkg counts × (src radius / bkg radius)². The ratio comes from the region files, so it assumes the expressions use `$SRCREG` and `$BKGREG`.
2. bin = 20 × ONTIME / net counts, rounded up to a multiple of 10 s. That is the average; a variable source has bins with fewer counts.
3. With fewer than 20 net counts the curve is one bin over the whole exposure, and the log says so.

Sources of the rule: SAS `esources` (used by the XMM pipeline) requires 18 counts per bin for pn, sets one width for all cameras, checked in the order pn, MOS2, MOS1, and rounds up to 10 s. 4XMM (Webb et al. 2020) uses 20 for pn, because χ² is inaccurate below about 10–20 counts per bin. esources accepts 5 counts for MOS when there is no pn; here MOS needs 20 as well, so χ² stays usable.

The first exposure of a folder that makes a light curve (pn, if ticked) sets the bin and the start time T0. Every other exposure on `auto` takes that bin, and all bins of the folder begin at T0 + n × bin, passed to evselect as `timemin`/`timemax`. `lc_timebin_<obsid>.txt` holds `BIN auto|manual PREFIX T0`.

## Pile-up check

`show_products.sh` compares all counts per live second in the src circle (0.2–12 keV) with the limit for a point source in Table 3 of the XMM-Newton Users Handbook (2.5% flux loss; background included):

| camera | mode (SUBMODE) | counts/s |
|---|---|---|
| pn | Full Frame, Extended Full Frame, Large Window, Small Window | 2, 0.7, 3, 25 |
| pn | Timing, Burst | 800, 60000 |
| MOS | Full Frame, Large Window (W3, W5), Small Window (W2, W4) | 0.5, 1.5, 4.5 |
| MOS | Timing uncompressed | 100 |

It warns above a third of the limit. The margin covers the photons outside the circle and brighter times of a variable source. An unknown mode shows `?`.

## Per-instrument keys

Defaults come from the user's scripts, except the four changes listed in SKILL.md → Pitfalls and the light-curve bin and band (script values in brackets). pn mincounts is 25 because the user asked for that (the script had 50). SAS defaults come from SAS 22.1 `config/<task>.par`.

| section (task) | key | pn | MOS1 / MOS2 | SAS default |
|---|---|---|---|---|
| General | `EVENT_PATTERN` | `*EPN*ImagingEvts.ds` | `*EMOS1_S*` / `*EMOS2_S*ImagingEvts.ds` | |
| | `WITH_U`, `U_PATTERN` | no | yes, `*EMOS1_U*` / `*EMOS2_U*ImagingEvts.ds` | |
| | `EBAND` | `(PI in [200:12000])` (script: 150:15000) | `(PI in [200:12000])` (scripts: 150:12000) | |
| Filter periods of high background (evselect) | `BKGRATE_TIMEBIN` | 100 s | 100 s | 1 |
| | `BKGRATE_EXPR` | `#XMMEA_EP && (PI>10000&&PI<12000) && (PATTERN<=4)` | `#XMMEA_EM && (PI>10000) && (PATTERN==0)` (spmos1.sas: `<=12`) | |
| Generate GTI (tabgtigen) | `THRESHOLD`, `GTI_EXPR` | `auto` (script: 0.4), `RATE<=$THRESHOLD` | `auto` (scripts: 0.35), same | |
| Filter event file with GTI | `FILTER_EXPR` | `#XMMEA_EP && gti(...) && (PI>150)` | `#XMMEA_EM && gti(...) && (PI>150)` | |
| Examine filtered file | `FLTRATE_TIMEBIN`, `FLTRATE_EXPR` | 100, `(PI in [10000:12000]) && (PATTERN<=4) && #XMMEA_EP` | 100, `(PI>10000) && (PATTERN==0) && #XMMEA_EM` (spmos1.sas: `<=12`) | 1 |
| Light curves (evselect, epiclccorr) | `LC_MAKE` | yes | yes (spmos scripts make none; the user asked for MOS light curves on 2026-11-12) | |
| | `LC_ENERGYCOL`, `LC_TIMEBIN`, `LC_EBAND`, `LC_SRC_EXPR`, `LC_BKG_EXPR`, `LC_ABSCORR` | PI, `auto` (script: 100), `(PI in [200:2000])` (script: `$EBAND`), `... (PATTERN<=4) && $SRCREG && $LC_EBAND`, yes | PI, `auto`, 0.2–2 keV, `#XMMEA_EM ... (PATTERN<=12) ...`, yes | PHA, 1, -, -, yes |
| Source spectrum (evselect) | `SRC_ENERGYCOL`, `SRC_BINSIZE`, `SRC_CHMIN`, `SRC_CHMAX` | PI, 5, 0, 20479 | PI, 5, 0, 11999 | PHA, 5, 0, 11999 |
| | `SRC_EXPR` | `#XMMEA_EP && (FLAG==0) && (PATTERN<=4) && $SRCREG && $EBAND` | `#XMMEA_EM && (FLAG==0) && (PATTERN<=12) && $SRCREG && $EBAND` | |
| Background spectrum | `BKG_SAME` + `BKG_*` | follows the source | follows the source | |
| backscale | | no parameters | no parameters | |
| rmfgen, arfgen | `DETMAPTYPE`, `PSFENERGY` | psf, 1.0 keV | psf, 2.0 keV (spmos leave the default) | flat, 2.0 |
| | `EXTENDED`, `MODELEE` | no, yes | no, yes | no, yes |
| | (fixed in `epic_spec.sh`) | `applyxcaladjustment=yes applyabsfluxcorr=yes` | same | yes, since SAS 22 |
| specgroup | `MINCOUNTS`, `OVERSAMPLE` | 25, 3 (script: not set) | 25, 3 | 25, - |
| | (set in `epic_spec.sh`) | `setbad`: channels outside `EBAND` and those the CCF calls bad (<100, ≥15000 eV) | same (<110, ≥9990 eV) | CCF |

All dsplot calls use `withx=yes withy=yes`; the first one in each script lacked them. Each `*_PLOT` key is off by default.

## The config file

`DATADIR/epic_spec.conf` has one line per key: `TARGET=`, `JOBS=`, `INSTRUMENTS=`, `FOLDERS=`, then `<inst>.<KEY>=VALUE` for pn, mos1 and mos2. Each value runs to the end of the line, with no quoting. The form writes the file on Run and reads it on open (except FOLDERS). `epic_spec.sh` takes only known keys, never `eval`s, and stops if a key of a ticked instrument is missing. "Reset to defaults" restores the table values.

## Product names

Per exposure (prefix p) in its folder:
- `p_evt_<obsid>.fits`, `p_bkgrate_<obsid>.fits`, `p_threshold_<obsid>.txt`, `p_bkggti_<obsid>.fits`, `p_flt_evt_<obsid>.fits`, `p_bkgrate_flt_<obsid>.fits`;
- with LC_MAKE: `p_src_lc_<obsid>.fits`, `p_bkg_lc_<obsid>.fits`, `p_lc_corr_<obsid>.fits`;
- `p_spec_<obsid>.fits`, `p_bkg_spec_<obsid>.fits`, `p_<obsid>.rmf`, `p_<obsid>.arf`, `p_<obsid>.ds`.

Per folder: `sasvers_<obsid>.read` and, with light curves, `lc_timebin_<obsid>.txt`. Plots go to `DATADIR/epic_products/p_{bkgrate,lc,spec}_<obsid>.png` and `DATADIR/epic_products.html`.

## Environment

- **Tk.** The form uses `$HEADAS/bin/wish8.6` (HEASoft, after `heainit`); Python's tkinter isn't needed. To see a Tcl error, run `wish8.6 epic_spec_form.tcl /tmp/t.conf DATADIR` by hand.
- **xmgrace** is needed only for dsplot plots. dsplot runs `sh -c xmgrace ...` and returns when the window is closed. It's packaged as `grace` on Debian/Ubuntu and Fedora; in a distrobox container, install it there only after asking. The `Cannot convert string ... FontStruct` warning is harmless.
- **gracebat** comes from the same package; `show_products.sh` uses it with FTOOLS via `ftenv.sh`.
- **Timing (RX J0420, i7-12700).** One Small Window folder with pn + 4 MOS exposures takes about 4 min. With 8 parallel jobs, 19 folders take roughly as long as the slowest few.
