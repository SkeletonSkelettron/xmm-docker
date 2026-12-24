---
name: xmm-regions
description: Source and background regions for XMM-Newton EPIC event lists (pn, MOS1, MOS2) after SAS emproc/epproc. By default Claude marks the src/bkg circles itself, with the rules learned from the user's hand-made regions (bkg on the same CCD and inside the readout window, no other source in it, not too far), checks them, and shows them to the user in ds9, one window per observation. Also covers interactive ds9 passes where the user marks circles one file at a time, finding a user's pattern, and comparing automatic with hand-made regions. Use this whenever the user wants src/bkg regions marked or reviewed, wants to open *ImagingEvts.ds files in ds9, talks about src/bkg .reg files, background placement, CCD or Small Window edges, or needs regions for extraction scripts, even without saying "skill".
---

# XMM-Newton src/bkg regions

This comes after the **xmm-sas-reduction** skill: each `<obsid>/` folder holds `*_EPN_*`, `*_EMOS1_*` and `*_EMOS2_*` `ImagingEvts.ds`. Every GUI step runs in the same visible runner window that skill uses (`scripts/start_runner.sh`, `scripts/sas_runner.sh`, jobs written as `NN_name.job.tmp` and then `mv`'d to `.job`). Start the runner if `pgrep -af 'sas_runner\.s[h]'` finds none. The **xmm-epic-spectra** skill uses the region files next, for light curves and spectra of pn, MOS1 and MOS2.

## Region conventions

- **File names.** One circle per file, ds9 format, `physical` coordinates, saved in the obsid folder. The ObsID (the folder name) goes before the extension, so files never share a name across folders:
  - `pn_src_<obsid>.reg`, `pn_bkg_<obsid>.reg`, `mos1_src_<obsid>.reg`, `mos1_bkg_<obsid>.reg`, `mos2_src_<obsid>.reg`, `mos2_bkg_<obsid>.reg`;
  - unscheduled MOS exposures get a `u`: `mos1u_*_<obsid>.reg`, `mos2u_*_<obsid>.reg`;
  - a PN that exists only as `U002` is still `pn_*`.

  The user asked for the ObsID in every generated file name (2026-11-12). Before that the regions were `pn_src.reg` etc. If old names turn up, rename them to the current scheme (`mv pn_src.reg pn_src_<obsid>.reg`) rather than mixing the two. If names differ between folders, say so, because later scripts expect one scheme.
- **The user's marking rules:**
  - the bkg is on the same CCD as the src, and inside the readout window in Small Window modes;
  - there is no other source (and not the target) in or right next to the bkg;
  - the bkg is not too far from the src;
  - for pn, the bkg is at the same RAWY as the src and in other columns. The user added this on 2026-12-24 as a general rule for every target, after ESA's advice (section 5).

## 1. Marking the regions (default: Claude marks, the user reviews)

The user taught the rules once by marking regions by hand. Now they want Claude to mark and then **show** them. Do this unless the user asks to mark by hand (section 3).

```bash
bash SKILL/scripts/auto_regions.sh DATA SCRATCH/auto [rules.tsv] > SCRATCH/auto_compare.tsv   # src+bkg for every exposure
bash SKILL/scripts/install_regions.sh SCRATCH/auto DATA    # copy into DATA/<obsid>/ under the names above, green
```

- **Rules.** Without a rules file, `scripts/default_rules.tsv` is used: it is derived from this user's own regions of RX J0420.0-5022 (section 4 and references/analysis.md). For another person or target, ask whether to use these rules or to derive new ones from a few hand-marked observations first (`derive_rules.sh`, section 4).
- **No overwriting.** `install_regions.sh` never overwrites an existing `.reg`, so hand-made regions always win. To replace one, the user removes it or saves over it in ds9.
- **Regions from before 2026-12-24.** The pn bkg circles of RX J0420.0-5022 and PSR J0108-1431 were made without the RAWY rule: they lie 18–35 rows from the src, in its own columns. The user has not asked to replace them. Offer it when pn is going to be rerun anyway, and keep the old files under another name.
- **Check before showing.** Run `analyze_regions.sh` and `coverage.sh` (section 4) and report it in one line: every pair on the same CCD, for pn `d_rawy` within about 3 pixels and `d_rawx` larger than both radii (4.1″ per pixel), `cov_frac` = 1 for every circle, no `hot_fap` < 0.01, src centroid offset small. Look at anything that fails before the user sees it.
- **Missing circles.** If an exposure has no bkg (`n_cand` 0 in the compare file, so no `*_bkg_<obsid>.reg`), say so; don't invent one.

## 2. Showing them in ds9 (review)

```bash
bash SKILL/scripts/review_regions.sh LOGDIR DATA/[0-9]*/
```

The script opens **one ds9 window per observation**. Every exposure (EPN, EMOS1, EMOS2, S before U) sits in its own tiled frame, with `-scale log -bin factor 16 -cmap heat` and its src/bkg circles loaded. When the window is closed, the next folder opens. Queue it as a job in the runner.

Before it starts, tell the user:
- **don't save regions in this pass**, because a save writes all the circles of a frame into one file;
- name any circle that looks wrong (folder + instrument), and say what is wrong.

Wait in the background for `ALL_FINISHED|STOPPED` in `LOGDIR/status.txt`. The user may comment in chat at any time.

**Fixing a circle the user rejects:**
- if the rule itself was wrong (another source nearby, outside the CCD, ...), fix the cause in the generator, regenerate, and reinstall that exposure (delete its two files first, after the user agrees);
- otherwise, open just that file with `process_ds9.sh` so the user can redraw it and save over `<inst>_src_<obsid>.reg` / `<inst>_bkg_<obsid>.reg`.

You can check an open window over XPA (`xpaget ds9 frame all`, `xpaget ds9 regions -system physical`), read-only.

## 3. Marking by hand in ds9 (when the user asks, or to learn rules)

Open the files one at a time and wait for each window to close. Within a folder the order is EPN → EMOS1 → EMOS2, with S before U, and all exposures are included. Then go to the next folder. Build the file list in the job, in that order:

```bash
files=(); for d in DATA/[0-9]*/; do for p in EPN EMOS1 EMOS2; do for f in "$d"*_${p}_*ImagingEvts.ds; do [ -e "$f" ] && files+=("$f"); done; done; done
bash SKILL/scripts/process_ds9.sh LOGDIR "${files[@]}"
```

ds9 opens with `-scale log -bin factor 16 -cmap heat` (that's `DS9_OPTS`). Before starting, check that the folders hold one PN, one MOS1 and one MOS2 `*ImagingEvts.ds` each, and tell the user about any extra U exposures.

To follow progress, wait in the background on `LOGDIR/status.txt` until the number of `FOLDER_DONE|STOPPED|ALL_FINISHED` lines grows. Then report the folder and list its `.reg` files. Region marking takes the user minutes to hours, so use a plain background `until` loop with no timeout rather than 30-minute monitors. `STOPPED` or `rc=127` means ds9 can't start; see references/analysis.md → "ds9 won't start".

**If the user switches to automatic marking mid-pass:**
1. Check that no `.reg` has been saved yet.
2. `kill -KILL` the `process_ds9.sh` process, then `kill -TERM` its ds9.
3. Append a `STOPPED` line to `status.txt`, so a waiting `until` loop ends.
4. Continue with section 1.

**Changing options mid-pass** (e.g. the user asks for other `DS9_OPTS`). Don't edit the running script. Instead:
1. `kill -STOP` the `process_ds9.sh` process.
2. Get its child ds9 with `pgrep -P <pid> -x ds9` and read that ds9's file from `/proc/<pid>/cmdline` + `cwd`.
3. `kill -KILL` the script. The open ds9 window stays, so no work is lost.
4. Queue a new job: `WAIT_PID=<ds9 pid> WAIT_FILE=<its file> DS9_OPTS=... process_ds9.sh LOGDIR <remaining files>`. The remaining files are all files minus those already in status.txt with `rc=0`, minus the open one.

## 4. Checking regions and finding the pattern

```bash
bash SKILL/scripts/analyze_regions.sh DATA > regions.tsv   # CCD of src/bkg, radii, distance, PA, off-axis, bkg density, hot-spot FAP
bash SKILL/scripts/coverage.sh DATA > coverage.tsv         # fraction of each circle on the CCD / readout window
bash SKILL/scripts/derive_rules.sh regions.tsv > rules.tsv # rules (per SUBMODE, pn/mos) from hand-made regions
```

- **Same CCD:** `src_ccd == bkg_ccd` and `bkg_nccd == 1` (pn on-axis is CCD 4, MOS is CCD 1).
- **Inside the active area:** `cov_frac ≈ 1`; also compare `min_edge_dist_as` with the radius.
- **No other source:** `hot_fap` ≥ ~0.01. That is the false-alarm probability of the brightest 10″ cell in the bkg. With ~60 pairs, one value around 0.005 is expected by chance.
- **Pattern:** group by `mode` (SUBMODE) and by pn vs MOS, then give medians and ranges of radii, distance and the bkg/src radius ratio. Also give the direction in the detector frame, `PA − PA_PNT`, because on the sky the PA changes with roll.

references/analysis.md explains every column and lists the pattern found for RX J0420.0-5022, as a worked example.

## 5. How the automatic regions are built

**src circle:** a fixed radius per mode, centred on the event centroid around `RA_OBJ`/`DEC_OBJ`. So the target must be the pointing target.

**bkg circle** must meet all of these:
- it is on the src CCD and fully inside the active box, with a 1″ margin;
- its centre is as close as possible to the typical distance;
- if several places are equally close, the one farthest from the edge wins;
- its counts show no significant excess over the CCD's typical level;
- it has no 10″ hot spot.

**The pn bkg** follows ESA's advice for point sources (XMM-SOC-CAL-TN-0018), so its row comes before its distance:
- its centre is at the RAWY of the src, within 2 pixels. The pn low-energy noise changes with the distance from the readout edge. In the 14 Small Window observations of RX J0420, the old circles, 18 rows lower, had 25% too much background at 0.2–0.3 keV;
- it shares no column with the src circle, because the src columns hold the out-of-time events;
- its near edge is about 50″ from the src in every mode (centre distance BR + 50″): beyond most of the PSF, but no farther, because the low-energy noise also differs between columns. In PSR J0108-1431 the outer columns had about twice the 0.2–0.3 keV noise of those nearer the src;
- 1.5 pixels stay free at the CCD edges, and the typical level comes from the same rows;
- if no place in that row passes the tests, the nearest possible row is taken and the script prints a `WARN`. Tell the user.

ESA has no such rule for MOS: the same CCD is enough.

The choice is **geometric**. Never pick the bkg with the fewest counts: that selects downward fluctuations and biases the background low.

`auto_regions.sh` writes cyan circles to `OUTDIR/<obsid>/<inst>_{src,bkg}_<obsid>.reg`. It never writes into the user's files. When hand-made regions exist, `compare.tsv` compares the two:
- `net_usrc_abkg` vs `net_user` is the user's src circle with the automatic bkg vs with the user's own, which isolates the bkg choice;
- on the reference dataset the two agreed to within ≤3%, except in one strongly flaring observation.

For a side-by-side visual check, queue `process_ds9_cmp.sh LOGDIR AUTODIR <files>`. It shows the hand-made regions in green and the automatic ones in cyan. Again, tell the user not to save.

Reprocessing the same ODFs moves the circles by only a few physical pixels (0.1″). emproc/epproc randomise event positions within a pixel, so the centroids shift slightly.

## Pitfalls that already happened

- Some events have **NULL X/Y** (no attitude yet, at the start of an exposure). One such event ruins a linear sky→DET fit. All scripts filter `!ISNULL(X) && !ISNULL(Y)`; keep that filter in any new code.
- **cfitsio** applies `[col ...]` before the row filter, so filtering on a column you didn't keep fails with "could not find column". Use ftlist's `columns=` parameter instead.
- In **Small Window** mode a cell grid has many partial cells at the window edge. Compute typical densities from cells that lie fully on the active area, and count empty cells too.
- Counts in MOS Small Window bkg circles can be tiny (1–20). Use Poisson tests, not Gaussian sigma.
