---
name: xmm-epic-spectra
description: Final XMM-Newton EPIC products for pn, MOS1 and MOS2 after SAS emproc/epproc and src/bkg regions - background-flare filtering (evselect rate curve, tabgtigen GTI), light curves with epiclccorr, source and background spectra, backscale, rmfgen, arfgen and specgroup - through a Tk form with one tab per instrument that shows each section of the user's scripts (xmm-pn-spectrum-lightcurves.sh, spmos1.sas, spmos2.sas) with editable parameters and expressions, then runs the ticked observation folders in parallel in the visible SAS runner window and shows the results as one page of plots. Use this whenever the user wants pn or MOS light curves or spectra, GTI or flare filtering, grouped spectra, RMF/ARF files, or asks about timebinsize, energycolumn PI/PHA, spectralbinsize, specchannelmax, detmaptype, psfenergy, mincounts or oversample for XMM data, or mentions those scripts, even without saying "skill".
---

# XMM-Newton EPIC light curves and spectra (pn, MOS1, MOS2)

This is the step after **xmm-sas-reduction** (emproc/epproc) and **xmm-regions** (`<inst>_src_<obsid>.reg` / `<inst>_bkg_<obsid>.reg` in each `<obsid>/` folder). It reproduces the user's scripts command by command, and only their parameters became form fields:
- **pn:** `xmm-pn-spectrum-lightcurves.sh`;
- **MOS:** `spmos1.sas` and `spmos2.sas`.

## How the user wants it

- **A form first.** It has a common part (target, parallel jobs, instruments, observations) and one tab each for PN, MOS1 and MOS2. Each tab has one frame per script section, every parameter and every `expression` can be edited, and grey notes show the SAS default where it differs. The values are saved and the form reopens with them.
- **Nothing ticked.** Observations start unticked, and the user ticks what to run. Never preselect folders, and never queue a run over all folders on your own. When something is new or changed, suggest one folder first.
- **ObsID in every file name.** Every product is `<prefix>_<name>_<obsid>.<ext>`: the prefix is `pn`, `mos1`, `mos2`, or `mos1u`/`mos2u` for unscheduled exposures, and `<obsid>` is the folder name. So the grouped spectra are `pn_<obsid>.ds`, `mos1_<obsid>.ds`, ..., with `<prefix>_<obsid>.rmf/.arf`, plus `sasvers_<obsid>.read`. The user asked for this so files never share a name across folders. The scripts' `…1`/`…spec` copies are gone, since they only existed to make names unique.
- **Light curves for every instrument.** spmos1/2.sas make none, but the user wants MOS light curves too, so `LC_MAKE` is on for MOS as well, with the same steps as pn (src/bkg evselect, then epiclccorr) and MOS expressions.
- **THRESHOLD is chosen per observation.** The user asked for this on 2026-12-24. The form's default is `auto`: each exposure gets its own value from its background curve (SAS `bkgoptrate`, with a noise limit; references/parameters.md). A typed number still works. A saved `epic_spec.conf` keeps its old numbers, so tell the user to pick `auto` in the tabs (or "Reset to defaults") when a form opens with 0.4/0.35.
- **The light-curve bin is chosen per observation, by one general rule.** The user asked for general recommendations, not values tuned to one target (2026-12-24). `LC_TIMEBIN` is `auto`: the shortest multiple of 10 s with on average at least 20 net counts per bin in pn (SAS `esources` and the 4XMM catalogue work this way). MOS takes the same bin and the same bin edges, so the curves can be compared bin by bin. Don't propose a bin by S/N. A typed number still works. The light-curve band is 0.2–2 keV; that is not an ESA value but was the best simple band for the user's two soft sources, so tell the user to raise it for a hard one.
- **Parallel.** The SAS tasks are single-threaded and slow, and the user asked for several observations at once: `JOBS` (the form's "Parallel jobs", default 8). In parallel mode the terminal shows one line per task, and the full output goes to the logs.
- **Plots off by default.** When one is ticked, dsplot opens xmgrace and that folder waits until the window is closed. With parallel jobs several windows can be open at once; say so.
- **Visible, sequential per folder, end status only**, the same as the other skills. Products stay in each observation folder.
- **Show the results after every run** without being asked (step 6).

## Run it

1. **Check the folders.** Each one needs `ccf.cif`, one `*SUM.SAS`, the event lists (`*EPN*`, `*EMOS1_S*`, `*EMOS2_S*ImagingEvts.ds`, plus `*_U*` for unscheduled MOS exposures) and the region files of the ticked instruments. Plots also need `command -v xmgrace`.
2. **Runner.** If `pgrep -af 'sas_runner\.s[h]'` finds none, start it with `scripts/start_runner.sh QUEUE` (see xmm-sas-reduction).
3. **Queue the form job**, with a marker file so you know when it ends:
   ```bash
   Q=<queue>; K=<this skill>/scripts; D=<DATADIR>; rm -f $Q/epic_job.finished
   printf 'bash %q/epic_spec_gui.sh %q\necho "rc=$?" > %q/epic_job.finished\n' "$K" "$D" "$Q" > $Q/70_epic.job.tmp && mv $Q/70_epic.job.tmp $Q/70_epic.job
   ```
4. **Tell the user the form is open,** that Run starts the ticked folders and instruments, and which plots are ticked. Then wait in the background with no timeout: `until [ -e $Q/epic_job.finished ]; do sleep 5; done`.
5. **Report.** `rc=3` means the form was cancelled. Otherwise read `D/epic_spec_logs/status.txt`:
   - `<obsid> <prefix> <task> rc=N | <last line>` per task; good means rc=0 and an ` ended: ` line;
   - `<obsid> <prefix> DONE|FAILED` per exposure; a failed task stops only that exposure;
   - `<obsid> FOLDER_DONE|FOLDER_FAILED` per folder, and `ALL_FINISHED` at the end.

   Full output is in `epic_spec_logs/<obsid>.log`. For progress, count the `FOLDER_` lines.
6. **Show the results.** Run this for the folders that finished. It takes a few seconds and needs `HEADAS`, plus `XMM_SAS` for libgfortran in a container:
   ```bash
   bash SKILL/scripts/show_products.sh DATADIR [OBSID...]
   ```
   For every exposure with a grouped spectrum it draws PNGs into `DATADIR/epic_products/`:
   - the high-energy background rate before filtering, with that instrument's THRESHOLD line and how many bins were kept;
   - the corrected light curve (made for every instrument by default), without the bins that have less than a fifth of the best bin's exposure;
   - the grouped, background-subtracted spectrum with the scaled background (counts/s/keV, log axes).

   It also writes `DATADIR/epic_products.html`: a summary table (exposure, mode, ks, net counts, bins kept, THRESHOLD with "(auto)" where it was chosen automatically, light-curve bin, mean rate, count rate as a percentage of the pile-up limit) with all images embedded. ⚠ marks exposures with less than half of the bins kept, and count rates above a third of the pile-up limit for that mode (XMM-Newton Users Handbook, Table 3). The pile-up mark is only a warning: tell the user and suggest `epatplot`, don't change the extraction on your own. Look at one or two PNGs (Read) to make sure they rendered, then send the page with SendUserFile (`display: render`). Point out anything the table makes obvious without judging the science, for example an exposure where THRESHOLD removed almost all the time. Report the chosen thresholds. If the user wants a cleaner background than the best signal-to-noise, they type a lower number.

7. **XSPEC loader**, when the user wants to fit (they asked for it once, so offer it after a run):
   ```bash
   bash SKILL/scripts/make_xspec.sh DATADIR [OBSID...]
   ```
   It writes `DATADIR/xspec_all.xcm` (every exposure), `xspec_pn.xcm` and `xspec_mos.xcm`:
   - one data group per spectrum, with the index→ObsID/prefix list in the header;
   - a `cd` into each folder before its `data` command, so the BACKFILE/RESPFILE/ANCRFILE names that specgroup wrote into the `.ds` resolve;
   - `ignore bad`, an energy range from the Tcl variables `emin`/`emax` (0.2–12 keV, the same as `EBAND`), then `plot ldata`.

   Run it with `xspec - DATADIR/xspec_all.xcm`. Inside a container XSPEC may not start (see Pitfalls), so the user runs it on the host, where the shared home paths are the same.

The pieces:
- `scripts/epic_spec_gui.sh [DATADIR]`: form, then run.
- `scripts/epic_spec_form.tcl CONFIG DATADIR`: just the form. It runs in HEASoft's `wish8.6`.
- `scripts/epic_spec.sh CONFIG LOGDIR FOLDER...`: just the run, from an existing `epic_spec.conf`.
- `scripts/auto_threshold.sh RATEFILE TIMEBIN [OUTFILE]`: the automatic THRESHOLD of one background curve; only reads the curve, so it can also check old runs.
- `scripts/auto_timebin.sh SRCCOUNTS BKGCOUNTS AREARATIO EVENTFILE [OUTFILE]`: the automatic light-curve bin, from count curves of the src and bkg circles.
- `scripts/make_xspec.sh DATADIR [OBSID...]`: XSPEC scripts that load the grouped spectra.

The fields, defaults and SAS defaults are in references/parameters.md. Read it when the user asks what a parameter does or how the `$PREFIX`/`$OBSID`/`$SRCREG` placeholders work.

## Stopping and cleaning up

- **Stop:** `bash scripts/stop_run.sh`. It freezes every `epic_spec.sh` process (all parallel folder jobs) and their whole process tree, then kills them. A plain kill misses the arfgen that epiclccorr runs internally. The runner window stays open.
- **Clean up** only after the user agrees. `bash scripts/trash_outputs.sh DATADIR [OBSID...]` lists the last run's products, i.e. those newer than `epic_spec.conf`; `--any-age` lists those from any run. Add `--move` to send them to the desktop trash. Never use `rm`. Region files and SAS products are never touched.
- An exposure stopped partway has partial products. Rerun it or trash its files.

## Pitfalls

- **SAS defaults are not the scripts' values:**
  - `energycolumn` PHA, `specchannelmax` 11999 (right for MOS, wrong for pn's 20479), `detmaptype` flat, `psfenergy` 2, `timebinsize` 1;
  - the scripts always pass every value explicitly, so keep that when adding steps;
  - spmos scripts leave `psfenergy` at 2.0 and set `oversample=3`; the pn script sets `psfenergy=1.0` and no oversample (the form uses 3 for pn too);
  - an empty OVERSAMPLE means "not passed".
- **Four defaults differ from the scripts on purpose.** The user approved them on 2026-12-24, after a check against ESA's threads and XMM-SOC-CAL-TN-0018:
  - pn `OVERSAMPLE` is 3 (script: not set), so groups are not much narrower than the energy resolution;
  - `EBAND` is 0.2–12 keV (scripts: 0.15–15 pn, 0.15–12 MOS), the calibrated range. specgroup also gets `setbad` for the channels outside it, so the first and last group end at the band. For MOS the CCF marks everything above 9.99 keV bad, so its spectra end there;
  - both MOS screen the background with `PATTERN==0` (spmos1.sas had `<=12`);
  - arfgen gets `applyxcaladjustment=yes applyabsfluxcorr=yes` explicitly, because they are the default only since SAS 22.

  A saved `epic_spec.conf` keeps its old values for the first three, and also `LC_TIMEBIN=100` and `LC_EBAND=$EBAND`; "Reset to defaults" in the form brings the new ones.
- **MOS alone after pn.** When only MOS is ticked and pn already has a light curve with an automatic or typed bin (`lc_timebin_<obsid>.txt`), MOS on `auto` takes that bin. If pn is rerun and its bin changes, rerun MOS too, or the curves no longer match.
- **MOS has few counts in a pn bin.** The common bin is chosen for pn, so a MOS bin often holds 2-5 counts, and an empty one comes out as 0 ± 0. That is fine for comparing the cameras by eye, not for χ² on MOS alone. For that, the user ticks only MOS in a folder without pn products, or types a longer bin.
- **Light-curve bins with little exposure.** Long bins are often cut by the GTIs. epiclccorr corrects for that (`FRACEXP`), but a bin with 1% exposure gives 0 ± 0 or one count. `show_products.sh` doesn't draw bins below a fifth of the best `FRACEXP`; anyone who uses the FITS file for a χ² or period test must drop them as well.
- **Matching binning.** The background spectrum must use the same energycolumn, binning and channels as the source spectrum, or specgroup's `backgndset` won't match. That is why "Same as source" is on by default.
- **A fixed THRESHOLD fits few observations.** The scripts' numbers (pn 0.4, MOS 0.35 counts/s) are ESA's reference values for a `PATTERN==0` curve, but the pn script and spmos1.sas count more patterns. With 0.4, pn of RX J0420 0844140401 kept 7 of 208 bins and pn of PSR J0108 0670750101 107 of 1267, although most of that time was quiet. `auto` avoids this; when the user types a number, compare it with the curve first.
- **Tcl variable traces.** The form's `sync` writes to the traced array `v`. Without its reentry guard the nested traces blow up exponentially with three tabs and the form hangs at start. Keep the guard.
- **Parallel safety.** Each folder job writes only its own folder and log. Status lines are short single appends. The per-task temp output is `LOGDIR/.last_<obsid>`, never a shared file.
- **No XSPEC in a container.** `xspec` may not start inside a container: missing `libpython3.x`, lapack/blas, and SAS's libextra libstdc++ is too old for it. `show_products.sh` computes the spectrum with ftlist + awk and draws it with `gracebat`. In grace's `xydxdy` set type the columns are `x y dx dy`.
- **Bash 5.2 `patsub_replacement`.** `expand()` quotes its replacements, so `&&` in expressions survives. Keep that.
- **zsh doesn't word-split** (`for f in $names`). Run these helpers with bash.
- **Don't edit or move a script while a run is using it.** Bash reads scripts as it goes, and the launcher calls the engine by path.
