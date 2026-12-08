# Form parameters and environment

## Contents
- Placeholders
- Common keys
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
| `$LC_EBAND` | the light-curve band; its default `$EBAND` means the same band |
| `$THRESHOLD` | the tab's GTI threshold |

Region files default to `$PREFIX_src_$OBSID.reg` / `$PREFIX_bkg_$OBSID.reg`. The GTI file inside FILTER_EXPR is `gti($PREFIX_bkggti_$OBSID.fits,TIME)`.

## Common keys

| key | default | meaning |
|---|---|---|
| `TARGET` | empty | only logged |
| `JOBS` | min(8, CPUs−2) | folders processed at the same time |
| `INSTRUMENTS` | `pn mos1 mos2` | which tabs run |
| `FOLDERS` | (none ticked) | written on Run, never restored on open |

## Per-instrument keys

Defaults come from the user's scripts. pn mincounts is 25 because the user asked for that (the script had 50). SAS defaults come from SAS 22.1 `config/<task>.par`.

| section (task) | key | pn | MOS1 / MOS2 | SAS default |
|---|---|---|---|---|
| General | `EVENT_PATTERN` | `*EPN*ImagingEvts.ds` | `*EMOS1_S*` / `*EMOS2_S*ImagingEvts.ds` | |
| | `WITH_U`, `U_PATTERN` | no | yes, `*EMOS1_U*` / `*EMOS2_U*ImagingEvts.ds` | |
| | `EBAND` | `(PI in [150:15000])` | `(PI in [150:12000])` | |
| Filter periods of high background (evselect) | `BKGRATE_TIMEBIN` | 100 s | 100 s | 1 |
| | `BKGRATE_EXPR` | `#XMMEA_EP && (PI>10000&&PI<12000) && (PATTERN<=4)` | `#XMMEA_EM && (PI>10000) && (PATTERN<=12)` / `(PATTERN==0)` | |
| Generate GTI (tabgtigen) | `THRESHOLD`, `GTI_EXPR` | 0.4, `RATE<=$THRESHOLD` | 0.35, same | |
| Filter event file with GTI | `FILTER_EXPR` | `#XMMEA_EP && gti(...) && (PI>150)` | `#XMMEA_EM && gti(...) && (PI>150)` | |
| Examine filtered file | `FLTRATE_TIMEBIN`, `FLTRATE_EXPR` | 100, `(PI in [10000:12000]) && (PATTERN<=4) && #XMMEA_EP` | 100, `(PI>10000) && (PATTERN<=12)` / `(PATTERN==0) && #XMMEA_EM` | 1 |
| Light curves (evselect, epiclccorr) | `LC_MAKE` | yes | yes (spmos scripts make none; the user asked for MOS light curves on 2026-11-12) | |
| | `LC_ENERGYCOL`, `LC_TIMEBIN`, `LC_EBAND`, `LC_SRC_EXPR`, `LC_BKG_EXPR`, `LC_ABSCORR` | PI, 100, `$EBAND`, `... (PATTERN<=4) && $SRCREG && $LC_EBAND`, yes | PI, 100, `$EBAND`, `#XMMEA_EM ... (PATTERN<=12) ...`, yes | PHA, 1, -, -, yes |
| Source spectrum (evselect) | `SRC_ENERGYCOL`, `SRC_BINSIZE`, `SRC_CHMIN`, `SRC_CHMAX` | PI, 5, 0, 20479 | PI, 5, 0, 11999 | PHA, 5, 0, 11999 |
| | `SRC_EXPR` | `#XMMEA_EP && (FLAG==0) && (PATTERN<=4) && $SRCREG && $EBAND` | `#XMMEA_EM && (FLAG==0) && (PATTERN<=12) && $SRCREG && $EBAND` | |
| Background spectrum | `BKG_SAME` + `BKG_*` | follows the source | follows the source | |
| backscale | | no parameters | no parameters | |
| rmfgen, arfgen | `DETMAPTYPE`, `PSFENERGY` | psf, 1.0 keV | psf, 2.0 keV (spmos leave the default) | flat, 2.0 |
| | `EXTENDED`, `MODELEE` | no, yes | no, yes | no, yes |
| specgroup | `MINCOUNTS`, `OVERSAMPLE` | 25, empty (not passed) | 25, 3 | 25, - |

All dsplot calls use `withx=yes withy=yes`; the first one in each script lacked them. Each `*_PLOT` key is off by default.

## The config file

`DATADIR/epic_spec.conf` has one line per key: `TARGET=`, `JOBS=`, `INSTRUMENTS=`, `FOLDERS=`, then `<inst>.<KEY>=VALUE` for pn, mos1 and mos2. Each value runs to the end of the line, with no quoting. The form writes the file on Run and reads it on open (except FOLDERS). `epic_spec.sh` takes only known keys, never `eval`s, and stops if a key of a ticked instrument is missing. "Reset to defaults" restores the table values.

## Product names

Per exposure (prefix p) in its folder:
- `p_evt_<obsid>.fits`, `p_bkgrate_<obsid>.fits`, `p_bkggti_<obsid>.fits`, `p_flt_evt_<obsid>.fits`, `p_bkgrate_flt_<obsid>.fits`;
- with LC_MAKE: `p_src_lc_<obsid>.fits`, `p_bkg_lc_<obsid>.fits`, `p_lc_corr_<obsid>.fits`;
- `p_spec_<obsid>.fits`, `p_bkg_spec_<obsid>.fits`, `p_<obsid>.rmf`, `p_<obsid>.arf`, `p_<obsid>.ds`.

Per folder: `sasvers_<obsid>.read`. Plots go to `DATADIR/epic_products/p_{bkgrate,lc,spec}_<obsid>.png` and `DATADIR/epic_products.html`.

## Environment

- **Tk.** The form uses `$HEADAS/bin/wish8.6` (HEASoft, after `heainit`); Python's tkinter isn't needed. To see a Tcl error, run `wish8.6 epic_spec_form.tcl /tmp/t.conf DATADIR` by hand.
- **xmgrace** is needed only for dsplot plots. dsplot runs `sh -c xmgrace ...` and returns when the window is closed. It's packaged as `grace` on Debian/Ubuntu and Fedora; in a distrobox container, install it there only after asking. The `Cannot convert string ... FontStruct` warning is harmless.
- **gracebat** comes from the same package; `show_products.sh` uses it with FTOOLS via `ftenv.sh`.
- **Timing (RX J0420, i7-12700).** One Small Window folder with pn + 4 MOS exposures takes about 4 min. With 8 parallel jobs, 19 folders take roughly as long as the slowest few.
