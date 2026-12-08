---
name: xmm-sas-reduction
description: Run the standard XMM-Newton SAS data preparation on downloaded observations - unpack the ODF .tar.gz archives into one folder per ObsID, then cifbuild + odfingest, then emproc + epproc - one step after another in a terminal window the user can watch, judging each task only by its final status. Use this whenever the user has XMM-Newton / EPIC ODF data (ObsID-named .tar.gz archives or ODF folders) and mentions SAS, cifbuild, odfingest, emproc, epproc, SAS_ODF, SAS_CCF, heainit or setsas, or asks to process, reduce or prepare XMM observations, even if they do not name every step. For src/bkg region marking and region files afterwards, use the xmm-regions skill; for pn and MOS light curves and spectra, the xmm-epic-spectra skill.
---

# XMM-Newton SAS reduction

Pipeline, per observation folder:

1. **Unpack** `<obsid>.tar.gz` into `<obsid>/` (plus the inner `<rev>_<obsid>.TAR`): `scripts/unpack_odf.sh DATADIR`
2. **cifbuild + odfingest**: `scripts/process_odf.sh LOGDIR DIR...`
3. **emproc + epproc**: `scripts/process_epic.sh LOGDIR DIR...`

The next steps belong to other skills:
- **xmm-regions**: ds9 region marking, region checks and automatic src/bkg regions.
- **xmm-epic-spectra**: GTI filtering, light curves, spectra, RMF/ARF and grouping for pn, MOS1 and MOS2, through a parameter form, run in parallel.

## How to run it

These habits come from the user who built this workflow. Keep them unless the current user asks otherwise:

- **Visible and sequential.** Run the SAS commands one after another in a terminal window the user can watch, not hidden in the background. They want to see progress and stay in control.
- **Judge only the end status.** Don't analyse SAS output. A task is fine when its exit code is 0 and its log ends with `<task>:- <task> (<version>) [...] ended: <date>`. A warning summary printed after that line is normal and not an error, for example odfingest's `HousekeepingParameterMissing` / `TranslationNotAvailable` or emproc's `GATTI flare screening`. Real failures show as `** <task>: error (...)` and a non-zero exit code.
- **Per-folder environment.** Each folder gets its own variables, and the products stay in the ODF folder:
  - before cifbuild: `SAS_ODF=<abs folder>`;
  - after cifbuild: `SAS_CCF=<abs folder>/ccf.cif`;
  - for emproc/epproc and everything after odfingest: `SAS_ODF=<abs folder>/<*SUM.SAS>`.

  The scripts do this and print each `export`, so the user can see it.
- **Ask when unsure.** For example, ask which terminal to use if the preferred one is missing, or what to do when a task fails. Report results briefly, one line per folder.
- **Show the result when a stage finishes**, without being asked. Here that means a per-folder table: each task's status and which event files came out (PN/MOS1/MOS2, S or U exposure). The next skills show their results visually: xmm-regions as a ds9 review, xmm-epic-spectra as `epic_products.html`.

## The runner window

Claude cannot type into a terminal that is already open, because TIOCSTI is disabled on modern kernels and tools like wtype/ydotool are usually missing. So the workflow opens **one** window. Its shell initialises HEASoft + SAS and then runs `scripts/sas_runner.sh`. That script runs every `*.job` file dropped into a queue folder, in name order, one at a time, and then waits for more. Every later step, including the ds9 passes of xmm-regions, goes into this same window.

```bash
bash scripts/start_runner.sh <DATADIR>/.sas_queue "XMM SAS runner"   # once
pgrep -af 'sas_runner\.s[h]'                                          # is it alive?
```

- `SAS_INIT` (default `heainit; setsas`, the usual shell aliases) sets how HEASoft/SAS get initialised.
- `TERMINAL_CMD` picks the terminal. By default it takes the first of ghostty, alacritty, konsole, gnome-terminal or xterm that is found.

Check with `command -v` first and ask the user if their preferred terminal is missing (see references/environment.md).

**Queue a job.** Write a small bash snippet to `NN_name.job.tmp` in the queue, then `mv` it to `NN_name.job`, so the runner never picks up a half-written file:

```bash
Q=<DATADIR>/.sas_queue; K=<this skill>/scripts
printf 'bash %q/process_odf.sh %q/logs_odf %s\n' "$K" "$Q" "<DATADIR>/[0-9]*/" > $Q/01_odf.job.tmp && mv $Q/01_odf.job.tmp $Q/01_odf.job
```

The glob stays unexpanded in the job and is expanded by bash when the job runs. The runner moves each job to `done/` before running it.

**Don't edit a script while a job is running it.** Bash reads scripts incrementally, so changing the file can break the running job. Write a new script and queue a new job instead.

## Watching progress

Each process script writes `LOGDIR/status.txt`. It holds one line per task, `<obsid> <task> rc=<n> | <last log line>`, and `ALL_FINISHED` at the end. The full logs are in `LOGDIR/<obsid>_<task>.log`. Wait with a background command that exits on the next event, and don't poll:

```bash
f=LOGDIR/status.txt; n=$(wc -l < "$f")
until [ "$(wc -l < "$f")" -gt "$n" ] || ! pgrep -f 'process_(odf|epic)\.s[h]' >/dev/null; do sleep 3; done; tail -n +$((n+1)) "$f"
```

(Or use a Monitor that streams new status lines, if available; a Monitor expires after 30 min, so re-arm it.) Report each folder in one line as it finishes. At the end, verify all of the following, and say what you checked:
- the number of `rc=0` lines;
- every log contains ` ended: `;
- no log has a `** <task>: error` line;
- the expected products exist: `ccf.cif` and `*SUM.SAS` after step 2, and `*EMOS1*Evts.ds`, `*EMOS2*Evts.ds` and `*EPN*Evts.ds` after step 3.

## Things that are normal

- Extra **unscheduled exposures** (`U002` etc.) next to the scheduled `S00x` ones, e.g. two MOS1 event lists in one folder. Sometimes PN exists only as `U002`.
- **Small Window modes** (`SUBMODE` `PrimeSmallWindow` for PN, `PrimePartialW2` for MOS). The ODF has only a few PN files and the run is short, yet event lists still come out.
- epproc taking a few seconds on Small Window data, or several minutes on Full Frame.

## Environment problems

Read `references/environment.md` when a program is "not found", FTOOLS or ds9 fail to start, Claude seems to run inside a container (distrobox/podman), or a GUI program the user mentions is missing.
