#!/usr/bin/env bash
# Usage: sas_runner.sh QUEUEDIR
# Runs *.job files dropped into QUEUEDIR (in name order), one at a time, then waits for more.
# Expects heainit + setsas already done in the calling shell.
q=$1
mkdir -p "$q/done"
printf '\e[1;33mSAS runner: waiting for jobs in %s (Ctrl-C to stop)\e[0m\n' "$q"
while true; do
    for job in "$q"/*.job; do
        [ -e "$job" ] || continue
        name=$(basename "$job")
        mv "$job" "$q/done/$name"
        printf '\n\e[1;33m>>> job %s\e[0m\n' "$name"
        bash "$q/done/$name"
        printf '\n\e[1;33m<<< job %s finished (rc=%s), waiting for next job\e[0m\n' "$name" "$?"
    done
    sleep 2
done
