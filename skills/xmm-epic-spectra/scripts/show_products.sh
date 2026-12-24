#!/usr/bin/env bash
# Usage: show_products.sh DATADIR [OBSID...]
# Quick-look plots of the epic_spec.sh products, per observation folder (default: every [0-9]* folder) and per
# exposure that has a grouped spectrum <prefix>_<obsid>.ds (prefix pn, mos1, mos1u, mos2, mos2u):
#   bkgrate  high-energy background rate before GTI filtering (<prefix>_bkgrate_<obsid>.fits), THRESHOLD line
#   lc       background-subtracted, corrected light curve (<prefix>_lc_corr_<obsid>.fits), where one was made
#   spec     grouped spectrum (<prefix>_<obsid>.ds) minus background, with the scaled background, counts/s/keV
# PNGs go to DATADIR/epic_products/<prefix>_{bkgrate,lc,spec}_<obsid>.png, and DATADIR/epic_products.html shows
# them all (images embedded, so the page can be opened or sent on its own). THRESHOLD is the value that
# epic_spec.sh used (<prefix>_threshold_<obsid>.txt), or for older products the one in DATADIR/epic_spec.conf;
# the light-curve bin is TIMEDEL of the curve. Exposures with less than half of the bins kept are marked in the table.
# Light-curve bins with less than a fifth of the best bin's exposure (FRACEXP) are not drawn: they hold a few counts
# at most and their errors mean nothing. The FITS file keeps them.
# Pile-up: the count rate in the src circle (0.2-12 keV, background included) as a percentage of the limit for a point
# source in that mode (XMM-Newton Users Handbook, Table 3). Above a third it is marked; the margin also covers the
# source photons outside the circle and brighter times. It is a warning only, nothing is changed.
# Needs HEASoft (ftlist) and gracebat.
# The spectrum is what XSPEC's "plot ldata" shows: groups from GROUPING, channels with QUALITY!=0 dropped,
# energies from the RMF EBOUNDS, background scaled by BACKSCAL and EXPOSURE; only bins with a positive
# net rate can be drawn on the log axis. Light-curve time is from the start of the background curve.
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
. "$here/ftenv.sh"
data=$(cd "${1:?usage: show_products.sh DATADIR [OBSID...]}" && pwd); shift
out=$data/epic_products
mkdir -p "$out"
command -v gracebat >/dev/null || { echo "gracebat (grace) not found" >&2; exit 1; }
conf=$data/epic_spec.conf
par() { local v; v=$(sed -n "s/^$1\.$2=//p" "$conf" 2>/dev/null); echo "${v:-$3}"; }   # par INST KEY DEFAULT

obs=("$@")
if [ ${#obs[@]} -eq 0 ]; then for d in "$data"/[0-9]*/; do obs+=("$(basename "$d")"); done; fi

key() { ftlist "$1" K < /dev/null | awk -v k="$2" '{n = substr($0, 1, 8); gsub(/ /, "", n)} n == k {sub(/^[^=]*= */, ""); sub(/ *\/.*/, ""); gsub(/[\x27 ]/, ""); print; exit}'; }
tab() { ftlist "$1" T columns="$2" rownum=no colheader=no < /dev/null; }

pile_limit() {  # pile_limit PREFIX SUBMODE -- counts/s, or nothing for an unknown mode
    case $1:$2 in
        pn:PrimeFullWindow) echo 2 ;; pn:PrimeFullWindowExtended) echo 0.7 ;; pn:PrimeLargeWindow) echo 3 ;;
        pn:PrimeSmallWindow) echo 25 ;; pn:FastTiming) echo 800 ;; pn:FastBurst) echo 60000 ;;
        mos*:PrimeFullWindow) echo 0.5 ;; mos*:PrimePartialW[35]) echo 1.5 ;; mos*:PrimePartialW[24]) echo 4.5 ;;
        mos*:FastUncompressed) echo 100 ;;
    esac
}

style='page size 720, 400
view 0.13, 0.14, 1.75, 0.86
title size 1.0
subtitle size 0.8
xaxis label char size 0.9
yaxis label char size 0.9
xaxis ticklabel char size 0.8
yaxis ticklabel char size 0.8
s0 line type 0
s0 symbol 1
s0 symbol size 0.35
s0 symbol color 1
s0 symbol fill pattern 1
s0 errorbar color 1
s0 errorbar size 0'

plot() {  # plot PNG PARAMS SETTYPE FILE [SETTYPE FILE]
    local png=$1 par=$2; shift 2
    local args=() pf=$out/.plot.par
    while [ $# -gt 0 ]; do args+=(-settype "$1" "$2"); shift 2; done
    printf '%s\n%s\n' "$style" "$par" > "$pf"
    gracebat "${args[@]}" -param "$pf" -hdevice PNG -printfile "$png" -hardcopy > /dev/null 2>&1 && [ -s "$png" ]
}

rows=
for o in "${obs[@]}"; do
    d=$data/$o
    for p in pn mos1 mos1u mos2 mos2u; do
        [ -e "$d/${p}_$o.ds" ] || continue
        i=${p%u}
        printf '%s %s ' "$o" "$p"
        how=; thr=$(par "$i" THRESHOLD 0.4)
        [ -s "$d/${p}_threshold_$o.txt" ] && read -r thr how < "$d/${p}_threshold_$o.txt"
        [[ $thr =~ ^[0-9.]+$ ]] || thr=   # "auto" in the form, but this older product does not say what it used
        [ "$how" = auto ] && how=' (auto)' || how=
        mode=$(key "$d/${p}_evt_$o.fits[EVENTS]" SUBMODE)

        #------- Background rate with the threshold, and the corrected light curve -------
        tab "$d/${p}_bkgrate_$o.fits[RATE]" TIME,RATE | awk 'NR == 1 {print $1 > "/dev/stderr"} $2 ~ /^-?[0-9.]/ {print $1, $2}' 2> "$out/.t0" > "$out/.bkg_raw"
        t0=$(cat "$out/.t0")
        awk -v t0="$t0" '{printf "%.4f %s\n", ($1 - t0) / 1000, $2}' "$out/.bkg_raw" > "$out/${p}_bkgrate_$o.dat"
        read -r nb nkeep tmax <<< "$(awk -v thr="$thr" '{n++; if ($2 <= thr + 0) k++; t = $1} END {print n, thr == "" ? "?" : k + 0, t}' "$out/${p}_bkgrate_$o.dat")"
        if [ -n "$thr" ]; then printf '0 %s\n%s %s\n' "$thr" "$tmax" "$thr"; else echo '0 0'; fi > "$out/${p}_thr_$o.dat"
        shown=$([ -n "$thr" ] && printf '%.4g' "$thr" || echo '?')$how
        plot "$out/${p}_bkgrate_$o.png" "title \"$o $p  high-energy background rate\"
subtitle \"red: THRESHOLD $shown counts/s; $nkeep of $nb bins kept\"
xaxis label \"Time (ks)\"
yaxis label \"Rate (counts/s)\"
s1 line color 2
s1 line linewidth 1.5
autoscale" xy "$out/${p}_bkgrate_$o.dat" xy "$out/${p}_thr_$o.dat" || echo -n "(bkg plot failed) "

        mean=- dt=-
        if [ -e "$d/${p}_lc_corr_$o.fits" ]; then
            dt=$(key "$d/${p}_lc_corr_$o.fits[RATE]" TIMEDEL); dt=$(awk -v x="$dt" 'BEGIN {printf "%g", x}')
            tab "$d/${p}_lc_corr_$o.fits[RATE]" TIME,RATE,ERROR,FRACEXP > "$out/.lc_raw"
            read -r nfew mean <<< "$(awk -v t0="$t0" -v f="$out/${p}_lc_$o.dat" '
                NR == FNR {if ($4 + 0 > m) m = $4 + 0; next}
                FNR == 1 {printf "" > f}
                $2 ~ /^-?[0-9.]/ && $3 ~ /^[0-9.]/ {w += $4; s += $2 * $4; if ($4 + 0 < 0.2 * m) few++; else printf "%.4f %s %s\n", ($1 - t0) / 1000, $2, $3 > f}
                END {printf "%d %.4f\n", few, w ? s / w : 0}' "$out/.lc_raw" "$out/.lc_raw")"   # mean weighted by exposure
            nlc=$(grep -c . "$out/${p}_lc_$o.dat")
            # axes from the points and their errors: autoscale cuts long error bars and leaves half of the time axis empty
            world=$(awk -v t="$tmax" '{a = $2 - $3; b = $2 + $3; if (NR == 1 || a < lo) lo = a; if (NR == 1 || b > hi) hi = b; if ($1 < x0) x0 = $1; if ($1 > t) t = $1}
                END {if (NR && hi > lo) {m = (hi - lo) / 20; printf "world xmin %g\nworld xmax %g\nworld ymin %g\nworld ymax %g", x0 - t / 50, t * 1.02, lo - m, hi + m}}' "$out/${p}_lc_$o.dat")
            plot "$out/${p}_lc_$o.png" "title \"$o $p  corrected source light curve\"
subtitle \"$nlc bins of $dt s, mean $mean counts/s$([ "$nfew" -gt 0 ] && echo "; $nfew with too little exposure not drawn")\"
xaxis label \"Time (ks)\"
yaxis label \"Net rate (counts/s)\"
autoscale
$world" xydy "$out/${p}_lc_$o.dat" || echo -n "(lc plot failed) "
        else
            rm -f "$out/${p}_lc_$o.png" "$out/${p}_lc_$o.dat"
        fi

        #------- Spectrum: groups, background scaling, energies from EBOUNDS -------------
        sexp=$(key "$d/${p}_$o.ds[SPECTRUM]" EXPOSURE); sbs=$(key "$d/${p}_$o.ds[SPECTRUM]" BACKSCAL)
        bexp=$(key "$d/${p}_bkg_spec_$o.fits[SPECTRUM]" EXPOSURE); bbs=$(key "$d/${p}_bkg_spec_$o.fits[SPECTRUM]" BACKSCAL)
        tab "$d/${p}_$o.rmf[EBOUNDS]" CHANNEL,E_MIN,E_MAX > "$out/.ebounds"
        tab "$d/${p}_bkg_spec_$o.fits[SPECTRUM]" CHANNEL,COUNTS > "$out/.bkgspec"
        tab "$d/${p}_$o.ds[SPECTRUM]" CHANNEL,COUNTS,QUALITY,GROUPING |
            awk -v se="$sexp" -v sb="$sbs" -v be="$bexp" -v bb="$bbs" -v fs="$out/${p}_spec_$o.dat" -v fb="$out/${p}_bkgspec_$o.dat" '
            FILENAME ~ /ebounds$/ {lo[$1] = $2; hi[$1] = $3; next}
            FILENAME ~ /bkgspec$/ {bk[$1] = $2; next}
            function flush(   w, x, r, e, rb) {
                if (!open) return
                w = e1 - e0; x = (e0 + e1) / 2
                r = (S - B * k) / se / w; e = sqrt(S + B * k * k) / se / w; rb = B * k / se / w
                ng++; if (r > 0) { printf "%g %g %g %g\n", x, r, w / 2, e > fs; np++ }   # grace xydxdy: x y dx dy
                if (rb > 0) printf "%g %g %g %g\n", x, rb, w / 2, sqrt(B) * k / se / w > fb
                open = 0
            }
            BEGIN {k = (sb / bb) * (se / be); printf "" > fs; printf "" > fb}
            {
                ch = $1; q = $3; g = $4
                if (g == 1) flush()
                if (q != 0 || lo[ch] < 0.15 || hi[ch] > 12) { flush(); next }
                if (!open) {open = 1; S = 0; B = 0; e0 = lo[ch]}
                S += $2; B += bk[ch]; e1 = hi[ch]; tot += $2; totb += bk[ch]
            }
            END {flush(); printf "%d %d %.1f %.1f %.6g\n", ng, np, tot - totb * k, se / 1000, tot / se}' "$out/.ebounds" "$out/.bkgspec" - > "$out/.specinfo"
        read -r ng np net sks crate < "$out/.specinfo"
        lim=$(pile_limit "$p" "$mode")
        pile=$([ -n "$lim" ] && awk -v r="$crate" -v l="$lim" 'BEGIN {x = 100 * r / l; printf (x < 1 ? "%.2f%%" : x < 10 ? "%.1f%%" : "%.0f%%"), x; if (3 * r > l) printf " ⚠"}' || echo '?')
        plot "$out/${p}_spec_$o.png" "title \"$o $p  spectrum (${p}_$o.ds), background subtracted\"
subtitle \"black: source - background ($np of $ng groups > 0); red: scaled background\"
xaxes scale Logarithmic
yaxes scale Logarithmic
xaxis label \"Energy (keV)\"
yaxis label \"Counts/s/keV\"
xaxis tick major 10
xaxis tick minor ticks 8
yaxis tick major 10
yaxis tick minor ticks 8
xaxis ticklabel format general
s1 line type 0
s1 symbol 0
s1 errorbar color 2
s1 errorbar size 0
autoscale
world xmin 0.15
world xmax 12" xydxdy "$out/${p}_spec_$o.dat" xydxdy "$out/${p}_bkgspec_$o.dat" || echo -n "(spectrum plot failed) "

        warn=; [ "$nkeep" != '?' ] && [ $((2 * nkeep)) -lt "$nb" ] && warn=' ⚠'
        rows+="$o|$p|$mode|$sks|$net|$nkeep/$nb$warn|$shown|$dt|$mean|$pile"$'\n'
        echo "ok"
    done
done
rm -f "$out"/.t0 "$out"/.bkg_raw "$out"/.ebounds "$out"/.bkgspec "$out"/.specinfo "$out"/.lc_raw "$out"/.plot.par
[ -n "$rows" ] || { echo "no grouped spectra (<prefix>_<obsid>.ds) found" >&2; exit 1; }

#------- One page with everything ------------------------------------------------------
html=$data/epic_products.html
img() { [ -s "$1" ] && printf '<img alt="%s" src="data:image/png;base64,%s">' "$(basename "$1")" "$(base64 -w 0 "$1")"; }
nobs=$(cut -d'|' -f1 <<< "$rows" | sort -u | grep -c .)
{
    cat <<'EOF'
<!doctype html><html><head><meta charset="utf-8"><title>EPIC products</title>
<style>
:root { --bg: #fff; --fg: #1d1d1f; --muted: #6e6e73; --line: #d2d2d7; --card: #f5f5f7; }
@media (prefers-color-scheme: dark) { :root { --bg: #1c1c1e; --fg: #f2f2f7; --muted: #a1a1a6; --line: #3a3a3c; --card: #2c2c2e; } }
body { background: var(--bg); color: var(--fg); font: 14px/1.45 system-ui, sans-serif; margin: 0 auto; max-width: 1500px; padding: 16px; }
h1 { font-size: 20px; margin: 0 0 4px; } p.meta { color: var(--muted); margin: 0 0 16px; }
.wrap { overflow-x: auto; } table { border-collapse: collapse; margin: 0 0 24px; }
th, td { border-bottom: 1px solid var(--line); padding: 4px 10px; text-align: right; white-space: nowrap; }
th:nth-child(-n+3), td:nth-child(-n+3) { text-align: left; } td a { color: inherit; }
section { background: var(--card); border-radius: 8px; margin: 0 0 16px; padding: 10px 12px; }
section h2 { font-size: 15px; margin: 0 0 8px; } h3 { color: var(--muted); font-size: 13px; margin: 8px 0 4px; }
.row { display: flex; flex-wrap: wrap; gap: 8px; }
.row img { background: #fff; border-radius: 4px; flex: 1 1 360px; max-width: 100%; min-width: 0; }
</style></head><body>
<h1>EPIC light curves and spectra</h1>
EOF
    printf '<p class="meta">%s · %d observations · from epic_spec.sh products (spectrum 0.15–12 keV)</p>\n' "$(date '+%Y-%m-%d %H:%M')" "$nobs"
    echo '<div class="wrap"><table><tr><th>ObsID</th><th>exposure</th><th>mode</th><th>exposure (ks)</th><th>net counts</th><th>bkg bins kept</th><th>THRESHOLD</th><th>light-curve bin (s)</th><th>mean net rate (counts/s)</th><th>rate / pile-up limit</th></tr>'
    while IFS='|' read -r o p m e n k t b r l; do
        [ -n "$o" ] && printf '<tr><td><a href="#o%s">%s</a></td><td>%s</td><td>%s</td><td>%s</td><td>%s</td><td>%s</td><td>%s</td><td>%s</td><td>%s</td><td>%s</td></tr>\n' "$o" "$o" "$p" "$m" "$e" "$n" "$k" "$t" "$b" "$r" "$l"
    done <<< "$rows"
    echo '</table></div>'
    cut -d'|' -f6 <<< "$rows" | grep -q '⚠' && echo '<p class="meta">⚠ in "bkg bins kept": less than half of the background bins were kept: look at the first plot of that exposure.</p>'
    cut -d'|' -f10 <<< "$rows" | grep -q '⚠' && echo '<p class="meta">⚠ in "rate / pile-up limit": the count rate is above a third of the limit for this mode (XMM-Newton Users Handbook, Table 3), so the spectrum may be distorted by pile-up. Check it with the SAS task epatplot.</p>'
    prev=
    while IFS='|' read -r o p m _; do
        [ -n "$o" ] || continue
        if [ "$o" != "$prev" ]; then [ -n "$prev" ] && echo '</section>'; printf '<section id="o%s"><h2>%s</h2>\n' "$o" "$o"; prev=$o; fi
        printf '<h3>%s · %s</h3><div class="row">%s%s%s</div>\n' "$p" "$m" \
            "$(img "$out/${p}_bkgrate_$o.png")" "$(img "$out/${p}_lc_$o.png")" "$(img "$out/${p}_spec_$o.png")"
    done <<< "$rows"
    [ -n "$prev" ] && echo '</section>'
    echo '</body></html>'
} > "$html"
echo "page: $html"
