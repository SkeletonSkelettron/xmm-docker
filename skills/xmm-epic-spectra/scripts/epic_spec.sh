#!/usr/bin/env bash
# Usage: epic_spec.sh CONFIG LOGDIR FOLDER [FOLDER...]
# EPIC light curves and spectra for pn, MOS1 and MOS2, following the user's scripts step by step
# (xmm-pn-spectrum-lightcurves.sh for pn, spmos1.sas / spmos2.sas for MOS), with every parameter read from
# CONFIG as written by epic_spec_form.tcl: TARGET=, INSTRUMENTS= (pn mos1 mos2), and <inst>.<KEY>=VALUE.
# Expects heainit + setsas already done. Each folder is processed in place, instrument after instrument; for
# MOS with WITH_U=yes the unscheduled exposure (U_PATTERN) is processed too, as mos1u / mos2u. A failed task
# stops only that exposure.
# Every product is <prefix>_<name>_<obsid>.<ext> (prefix pn, mos1, mos2, mos1u, mos2u; obsid = folder name):
# _evt, _bkgrate, _bkggti, _flt_evt, _bkgrate_flt, [_src_lc, _bkg_lc, _lc_corr], _spec, _bkg_spec .fits,
# <prefix>_<obsid>.rmf/.arf, the grouped spectrum <prefix>_<obsid>.ds, and sasvers_<obsid>.read per folder.
# In expressions and region file names, $OBSID, $PREFIX, $SRCREG/$BKGREG (circle from the region file),
# $EBAND, $LC_EBAND and $THRESHOLD are replaced by their values. Plots (dsplot) wait until closed.
# THRESHOLD=auto: auto_threshold.sh picks it for each exposure from its own background curve. The value used is
# kept in <prefix>_threshold_<obsid>.txt ("VALUE auto" or "VALUE manual").
# LC_TIMEBIN=auto: auto_timebin.sh picks the bin from the first exposure of the folder that makes a light curve (pn
# if it is ticked), and every other camera on auto takes the same bin, so the curves can be compared bin by bin. If
# pn is not in this run but made its light curve earlier, its bin is taken. lc_timebin_<obsid>.txt keeps
# "BIN auto|manual PREFIX T0". All bins of a folder start on one grid, T0 + n * bin, also with typed numbers.
# JOBS=N in CONFIG (default 1) processes N folders at the same time; the SAS tasks are single-threaded, so
# this is what makes a big run faster. With N > 1 the terminal shows one line per task and the full output
# goes only to the logs.
# LOGDIR/status.txt: "<obsid> <prefix> <task> rc=N | last line" per task, "<obsid> <prefix> DONE|FAILED" per
# exposure, "<obsid> FOLDER_DONE|FOLDER_FAILED" per folder, ALL_FINISHED at the end; LOGDIR/<obsid>.log.
set -o pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)

conf=$1 logdir=$2; shift 2
keys=" SRCREGFILE BKGREGFILE EBAND EVENT_PATTERN WITH_U U_PATTERN
       BKGRATE_TIMEBIN BKGRATE_EXPR BKGRATE_PLOT THRESHOLD GTI_EXPR FILTER_EXPR
       FLTRATE_TIMEBIN FLTRATE_EXPR FLTRATE_PLOT
       LC_MAKE LC_ENERGYCOL LC_TIMEBIN LC_EBAND LC_SRC_EXPR LC_BKG_EXPR LC_ABSCORR LC_PLOT
       SRC_ENERGYCOL SRC_BINSIZE SRC_CHMIN SRC_CHMAX SRC_EXPR
       BKG_ENERGYCOL BKG_BINSIZE BKG_CHMIN BKG_CHMAX BKG_EXPR
       DETMAPTYPE PSFENERGY EXTENDED MODELEE MINCOUNTS OVERSAMPLE "
keys=$(echo $keys); keys=" $keys "
TARGET= INSTRUMENTS= JOBS=1
declare -A cfg
while IFS= read -r line || [ -n "$line" ]; do
    [[ $line == *=* ]] || continue
    k=${line%%=*}
    case $k in
        TARGET|INSTRUMENTS|JOBS) printf -v "$k" '%s' "${line#*=}" ;;
        pn.*|mos1.*|mos2.*) [[ $keys == *" ${k#*.} "* ]] && cfg[$k]=${line#*=} ;;
    esac
done < "$conf"
[ -n "$INSTRUMENTS" ] || { echo "$conf: INSTRUMENTS missing" >&2; exit 1; }
[[ $JOBS =~ ^[1-9][0-9]*$ ]] || JOBS=1
for i in $INSTRUMENTS; do
    for k in $keys; do [ -n "${cfg[$i.$k]+x}" ] || { echo "$conf: $i.$k missing" >&2; exit 1; }; done
done

mkdir -p "$logdir"
logdir=$(cd "$logdir" && pwd)
status=$logdir/status.txt
: > "$status"

use() {  # use INST -- the instrument's parameters as plain variables
    local k
    for k in $keys; do printf -v "$k" '%s' "${cfg[$1.$k]}"; done
}

expand() {  # an expression with its $NAME placeholders replaced (quoted replacements: & stays literal)
    local e=$1
    e=${e//'$OBSID'/"$obs"}
    e=${e//'$PREFIX'/"$pre"}
    e=${e//'$SRCREG'/"$SRCREG"}
    e=${e//'$BKGREG'/"$BKGREG"}
    e=${e//'$LC_EBAND'/"$LC_EBAND_X"}
    e=${e//'$EBAND'/"$EBAND"}
    e=${e//'$THRESHOLD'/"$THR"}
    printf '%s' "$e"
}

say() {  # say TEXT -- to the log, and to the terminal unless folders run in parallel
    if [ "$JOBS" -gt 1 ]; then printf '%b\n' "$1" >> "$log"; else printf '%b\n' "$1" | tee -a "$log"; fi
}

run() {  # run CMD ARGS... -- prints the command like a prompt, runs it, records rc + last line
    local a shown= rc last=$logdir/.last_$obs
    for a in "$@"; do
        if [[ $a == *=*[[:space:]\&\|\<\>\(\)\#]* ]]; then shown+=" ${a%%=*}='${a#*=}'"; else shown+=" $a"; fi
    done
    say "\n\e[1;32m$obs $pre\e[0m \e[1;34m$PWD\e[0m λ$shown"
    if [ "$JOBS" -gt 1 ]; then
        "$@" > "$last" 2>&1; rc=$?; cat "$last" >> "$log"
        printf '%s %-5s %-10s rc=%s\n' "$obs" "$pre" "$1" "$rc"
    else
        "$@" 2>&1 | tee "$last" | tee -a "$log"; rc=${PIPESTATUS[0]}
    fi
    printf '%s %s %s rc=%s | %s\n' "$obs" "$pre" "$1" "$rc" "$(grep -v '^\s*$' "$last" | tail -n 1)" >> "$status"
    rm -f "$last"
    return "$rc"
}

auto_threshold() { bash "$here/auto_threshold.sh" "$@"; }   # as a function, so logs and status show its name
auto_timebin() { bash "$here/auto_timebin.sh" "$@"; }

key() {  # key FILE[EXT] NAME -- one FITS header value
    (. "$here/ftenv.sh"; ftlist "$1" K include="$2" < /dev/null) |
        awk -v k="$2" '{n = substr($0, 1, 8); gsub(/ /, "", n)} n == k {sub(/^[^=]*= */, ""); sub(/ *\/.*/, ""); print; exit}'
}

lc_timebin() {  # the bin (TB) and time range (TMIN, TMAX) of this exposure's light curves; see LC_TIMEBIN=auto above
    local evt=${p}_flt_evt$o.fits rec=lc_timebin$o.txt c=.lc_counts_$p$o t0 t1 how=auto
    t0=$(key "$evt[EVENTS]" TSTART) t1=$(key "$evt[EVENTS]" TSTOP)
    [ -n "$t0" ] && [ -n "$t1" ] || { echo "$obs $pre no TSTART/TSTOP in $evt" | tee -a "$status"; return 1; }
    if [ "$LC_TIMEBIN" != auto ]; then
        TB=$LC_TIMEBIN how=manual
    elif [ -n "$LCBIN" ]; then
        TB=$LCBIN
    else
        for r in src bkg; do
            [ $r = src ] && e=$LC_SRC_EXPR || e=$LC_BKG_EXPR
            run evselect table="$evt:EVENTS" energycolumn="$LC_ENERGYCOL" withrateset=yes rateset="${c}_$r.fits" \
                timecolumn=TIME timebinsize=100 maketimecolumn=yes makeratecolumn=no expression="$(expand "$e")" || return
        done
        run auto_timebin "${c}_src.fits" "${c}_bkg.fits" "$AREARATIO" "$evt" "$c.txt" || return
        read -r TB < "$c.txt"; rm -f "${c}_src.fits" "${c}_bkg.fits" "$c.txt"
    fi
    if [ -z "$LCBIN" ]; then LCBIN=$TB LCT0=$t0; echo "$TB $how $p $t0" > "$rec"; fi
    read -r TMIN TMAX <<< "$(awk -v z="$LCT0" -v a="$t0" -v b="$t1" -v d="$TB" 'function flo(x) {return (x < int(x)) ? int(x) - 1 : int(x)}
        BEGIN {printf "%.6f %.6f\n", z + flo((a - z) / d + 1e-6) * d, z - flo((z - b) / d + 1e-6) * d}')"
    say "light curve bin $TB s ($how), bins start at $LCT0 + n * $TB s"
    [ "$JOBS" -gt 1 ] && printf '%s %-5s LC_TIMEBIN=%s (%s)\n' "$obs" "$pre" "$TB" "$how"
    return 0
}

plot() {  # plot TABLE -- dsplot RATE vs TIME; dsplot returns only when its xmgrace window is closed
    say "\e[1;33mplot open; the run goes on when it is closed\e[0m"
    run dsplot table="$1" withx=yes x=TIME withy=yes y=RATE
}

exposure() {  # exposure EVENTFILE -- all steps for one event list, products named $pre_..._$obs; stops at the first failure
    local f coord o=_$obs p=$pre r e TB TMIN TMAX AREARATIO rad=()
    say "\n\e[1;33m----- $obs $pre: $1 -----\e[0m"

    #------- Source and background circles from the region files (physical X,Y) -------
    for r in SRC BKG; do
        f=${r}REGFILE; f=$(expand "${!f}")
        coord=$(awk 'BEGIN{FS = "("};/circle/{print $2; exit}' "$f" 2>/dev/null | awk 'BEGIN{FS = ")"};{print $1}')
        [ -n "$coord" ] || { echo "$obs $pre no circle in $f" | tee -a "$status"; return 1; }
        printf -v "${r}REG" '((X,Y) in circle(%s))' "$coord"
        rad+=("${coord##*,}")
    done
    AREARATIO=$(awk -v s="${rad[0]}" -v b="${rad[1]}" 'BEGIN {printf "%.6f", (s / b)^2}')
    LC_EBAND_X=${LC_EBAND//'$EBAND'/"$EBAND"}

    run cp -f "$1" "${p}_evt$o.fits" || return

    #------- Filter periods of high background ---------------------------------------
    run evselect table="${p}_evt$o.fits" withrateset=yes rateset="${p}_bkgrate$o.fits" timecolumn=TIME \
        maketimecolumn=yes timebinsize="$BKGRATE_TIMEBIN" makeratecolumn=yes \
        expression="$(expand "$BKGRATE_EXPR")" || return
    if [ "$BKGRATE_PLOT" = yes ]; then plot "${p}_bkgrate$o.fits" || return; fi

    #------- THRESHOLD: a number, or chosen from this exposure's background curve -----
    THR=$THRESHOLD   # not THRESHOLD itself: a U exposure after this one needs its own auto value
    rm -f "${p}_threshold$o.txt"
    if [ "$THRESHOLD" = auto ]; then
        run auto_threshold "${p}_bkgrate$o.fits" "$BKGRATE_TIMEBIN" "${p}_threshold$o.txt" || return
        read -r THR _ < "${p}_threshold$o.txt"
        [ -n "$THR" ] || { echo "$obs $pre no THRESHOLD from auto_threshold" | tee -a "$status"; return 1; }
        [ "$JOBS" -gt 1 ] && printf '%s %-5s THRESHOLD=%s (auto)\n' "$obs" "$pre" "$THR"
    else
        echo "$THRESHOLD manual" > "${p}_threshold$o.txt"
    fi

    #------- Generate GTI ------------------------------------------------------------
    run tabgtigen table="${p}_bkgrate$o.fits" expression="$(expand "$GTI_EXPR")" gtiset="${p}_bkggti$o.fits" || return

    #------- Filter event file with GTI ----------------------------------------------
    run evselect table="${p}_evt$o.fits" withfilteredset=yes filteredset="${p}_flt_evt$o.fits" \
        destruct=yes keepfilteroutput=yes expression="$(expand "$FILTER_EXPR")" || return

    #------- Examine filtered file ---------------------------------------------------
    run evselect table="${p}_flt_evt$o.fits" withrateset=yes rateset="${p}_bkgrate_flt$o.fits" timecolumn=TIME \
        timebinsize="$FLTRATE_TIMEBIN" makeratecolumn=yes maketimecolumn=yes \
        expression="$(expand "$FLTRATE_EXPR")" || return
    if [ "$FLTRATE_PLOT" = yes ]; then plot "${p}_bkgrate_flt$o.fits:RATE" || return; fi

    #------- Source and background light curves (pn script; off by default for MOS) ---
    if [ "$LC_MAKE" = yes ]; then
        lc_timebin || return
        run evselect table="${p}_flt_evt$o.fits:EVENTS" energycolumn="$LC_ENERGYCOL" \
            withrateset=yes rateset="${p}_src_lc$o.fits" timecolumn=TIME timebinsize="$TB" \
            withtimeranges=yes timemin="$TMIN" timemax="$TMAX" \
            maketimecolumn=yes makeratecolumn=yes expression="$(expand "$LC_SRC_EXPR")" || return
        run evselect table="${p}_flt_evt$o.fits:EVENTS" energycolumn="$LC_ENERGYCOL" \
            withrateset=yes rateset="${p}_bkg_lc$o.fits" timecolumn=TIME timebinsize="$TB" \
            withtimeranges=yes timemin="$TMIN" timemax="$TMAX" \
            maketimecolumn=yes makeratecolumn=yes expression="$(expand "$LC_BKG_EXPR")" || return
        run epiclccorr srctslist="${p}_src_lc$o.fits" eventlist="${p}_flt_evt$o.fits" \
            outset="${p}_lc_corr$o.fits" withbkgset=yes bkgtslist="${p}_bkg_lc$o.fits" \
            applyabsolutecorrections="$LC_ABSCORR" || return
        if [ "$LC_PLOT" = yes ]; then plot "${p}_lc_corr$o.fits" || return; fi
    fi

    #------- Create the source and background spectra --------------------------------
    run evselect table="${p}_flt_evt$o.fits" withspectrumset=yes spectrumset="${p}_spec$o.fits" \
        energycolumn="$SRC_ENERGYCOL" spectralbinsize="$SRC_BINSIZE" withspecranges=yes \
        specchannelmin="$SRC_CHMIN" specchannelmax="$SRC_CHMAX" expression="$(expand "$SRC_EXPR")" || return
    run evselect table="${p}_flt_evt$o.fits" withspectrumset=yes spectrumset="${p}_bkg_spec$o.fits" \
        energycolumn="$BKG_ENERGYCOL" spectralbinsize="$BKG_BINSIZE" withspecranges=yes \
        specchannelmin="$BKG_CHMIN" specchannelmax="$BKG_CHMAX" expression="$(expand "$BKG_EXPR")" || return

    #------- Compute areas of source/background spectra ------------------------------
    run backscale spectrumset="${p}_spec$o.fits" badpixlocation="${p}_flt_evt$o.fits" || return
    run backscale spectrumset="${p}_bkg_spec$o.fits" badpixlocation="${p}_flt_evt$o.fits" || return

    #------- Create response matrix and ancillary file -------------------------------
    run rmfgen spectrumset="${p}_spec$o.fits" rmfset="${p}$o.rmf" || return
    local psf=(); [ "$DETMAPTYPE" = psf ] && psf=(psfenergy="$PSFENERGY")
    # Both effective-area corrections are the default only since SAS 22, so they are passed explicitly.
    run arfgen spectrumset="${p}_spec$o.fits" arfset="${p}$o.arf" withrmfset=yes rmfset="${p}$o.rmf" \
        badpixlocation="${p}_flt_evt$o.fits" detmaptype="$DETMAPTYPE" "${psf[@]}" \
        extendedsource="$EXTENDED" modelee="$MODELEE" applyxcaladjustment=yes applyabsfluxcorr=yes || return

    #------- Group the spectrum ------------------------------------------------------
    # The scripts' copies (pn_spec1.fits, mos1spec.fits, ...) only gave unique names; the ObsID does that now.
    # Channels outside $EBAND are empty by selection. They are set bad together with the channels that the CCF
    # calls bad (it keeps 100-15000 eV for pn, 110-9990 eV for MOS); otherwise the first and the last group
    # would reach across them and XSPEC would compare the model with counts that were cut away.
    local ovs=() bad=() lo hi b=$SRC_BINSIZE re='PI +[iI][nN] +\[([0-9]+):([0-9]+)\]'
    [ -n "$OVERSAMPLE" ] && ovs=(oversample="$OVERSAMPLE")
    if [ "$SRC_ENERGYCOL" = PI ] && [[ $SRC_EXPR == *'$EBAND'* && $EBAND =~ $re ]]; then
        lo=${BASH_REMATCH[1]} hi=${BASH_REMATCH[2]}
        case $p in pn*) ((lo<100)) && lo=100; ((hi>15000)) && hi=15000;; *) ((lo<110)) && lo=110; ((hi>9990)) && hi=9990;; esac
        bad=(setbad="0-$(((lo+b-1)/b-1)),$((hi/b))-$((SRC_CHMAX/b))")
    fi
    run specgroup spectrumset="${p}_spec$o.fits" mincounts="$MINCOUNTS" "${ovs[@]}" "${bad[@]}" rmfset="${p}$o.rmf" \
        arfset="${p}$o.arf" backgndset="${p}_bkg_spec$o.fits" groupedset="${p}$o.ds" || return
}

folder() {  # every ticked instrument (and U exposure) of the current folder; returns 1 if any failed
    local sum ev bad=0 i b how t
    sum=( *SUM.SAS )
    [ ${#sum[@]} -eq 1 ] || { echo "$obs expected exactly one *SUM.SAS" | tee -a "$status"; return 1; }
    export SAS_CCF=$PWD/ccf.cif SAS_ODF=$PWD/${sum[0]}
    say "export SAS_CCF=$SAS_CCF\nexport SAS_ODF=$SAS_ODF"
    say "TARGET=$TARGET OBSID=$(grep '/ Observation Identifier' < "${sum[0]}" | awk '{print $1}')"
    sasversion > "sasvers_$obs.read" || return 1
    LCBIN= LCT0=   # light-curve bin and start time shared by the cameras of this folder; from an earlier pn run if pn is not in this one
    if [[ " $INSTRUMENTS " != *" pn "* ]] && [ -e "pn_lc_corr_$obs.fits" ] && [ -s "lc_timebin_$obs.txt" ]; then
        read -r b how i t < "lc_timebin_$obs.txt"
        [ "$i" = pn ] && [ -n "$t" ] && LCBIN=$b LCT0=$t && say "light-curve bin $b s from the earlier pn light curve"
    fi
    for i in $INSTRUMENTS; do
        use "$i"
        ev=( $EVENT_PATTERN )
        pre=$i
        if [ ${#ev[@]} -ne 1 ] || [ ! -f "${ev[0]}" ]; then
            echo "$obs $pre expected one file matching $EVENT_PATTERN" | tee -a "$status"; echo "$obs $pre FAILED" >> "$status"; bad=1
        elif exposure "${ev[0]}"; then echo "$obs $pre DONE" >> "$status"
        else echo "$obs $pre FAILED" >> "$status"; bad=1
        fi
        [ "$WITH_U" = yes ] && [ -n "$U_PATTERN" ] || continue
        for f in $U_PATTERN; do
            [ -f "$f" ] || continue
            pre=${i}u
            if exposure "$f"; then echo "$obs $pre DONE" >> "$status"; else echo "$obs $pre FAILED" >> "$status"; bad=1; fi
            break
        done
    done
    return $bad
}

one() {  # one FOLDER -- everything for one observation folder
    obs=$(basename "$1")
    log=$logdir/$obs.log
    : > "$log"
    printf '\n\e[1;33m===== %s (%s) =====\e[0m\n' "$obs" "$INSTRUMENTS"
    if cd "$1" && folder; then
        echo "$obs FOLDER_DONE" >> "$status"
        [ "$JOBS" -gt 1 ] && printf '\e[1;32m%s done\e[0m\n' "$obs"
    else
        echo "$obs FOLDER_FAILED" >> "$status"
        printf '\e[1;31m%s: a step failed (see %s), going on with the next folder\e[0m\n' "$obs" "$log"
    fi
}

shopt -s nullglob
if [ "$JOBS" -gt 1 ]; then
    printf '\e[1;33m%d folders, %d at a time; one line per task here, full output in %s/<obsid>.log\e[0m\n' "$#" "$JOBS" "$logdir"
    for dir in "$@"; do
        while [ "$(jobs -rp | wc -l)" -ge "$JOBS" ]; do wait -n; done
        ( one "$dir" ) &
    done
    wait
else
    for dir in "$@"; do one "$dir"; done
fi

printf '\n\e[1;33m===== DONE =====\e[0m\n'
grep -E 'FOLDER_|FAILED|rc=[1-9]' "$status"
echo ALL_FINISHED >> "$status"
