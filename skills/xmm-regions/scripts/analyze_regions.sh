#!/usr/bin/env bash
# Usage: analyze_regions.sh DATADIR > regions.tsv
# For every <inst>_src_<obsid>.reg / <inst>_bkg_<obsid>.reg pair (ds9 circles, physical coords) in DATADIR/<obsid>/:
# CCD of src and bkg events, radii, separation, PA of bkg w.r.t. src, off-axis angles,
# bkg density vs. the CCD's typical density, the false-alarm probability of the brightest 10" cell in bkg, and
# d_rawx/d_rawy, bkg minus src mean RAWX/RAWY in pixels (pn: d_rawy near 0 and |d_rawx| above both radii are wanted).
# Events: FLAG==0, PI 200-10000, PATTERN<=4 (pn) / <=12 (MOS). 1 physical pixel = 0.05".
. "$(dirname "$0")/ftenv.sh"
data=$(cd "$1" && pwd)
tmp=$(mktemp -d)

circle() { sed -n 's/^circle(\([^,]*\),\([^,]*\),\([^)]*\)).*/\1 \2 \3/p' "$1" | head -n 1; }
key() { awk -v k="$1" '{n = substr($0, 1, 8); gsub(/ /, "", n)} n == k {sub(/^[^=]*= */, ""); sub(/ *\/.*/, ""); gsub(/[\x27 ]/, ""); print; exit}' "$tmp/hdr"; }

printf 'obs\tinst\tevt\tmode\tsrc_ccd\tsrc_ccd_frac\tbkg_ccd\tbkg_ccd_frac\tbkg_nccd\tsrc_r_as\tbkg_r_as\tr_ratio\tdist_as\tdist_over_srcr\tpa_deg\toffax_src_am\toffax_bkg_am\tsrc_cnt\tbkg_cnt\tbkg_dens_ratio\thot_fap\thot_ncell\tsrc_cen_off_as\td_rawx\td_rawy\n'

for dir in "$data"/[0-9]*/; do
    obs=$(basename "$dir")
    cd "$dir" || continue
    for src in *_src_$obs.reg; do
        [ -e "$src" ] || continue
        inst=${src%_src_$obs.reg}; bkg=${inst}_bkg_$obs.reg
        [ -e "$bkg" ] || { echo "WARN $obs $inst: no bkg" >&2; continue; }
        case $inst in
            pn)    evt=$(ls *_EPN_*ImagingEvts.ds | head -n 1); pat=4 ;;
            mos1)  evt=$(ls *_EMOS1_S*ImagingEvts.ds | head -n 1); pat=12 ;;
            mos2)  evt=$(ls *_EMOS2_S*ImagingEvts.ds | head -n 1); pat=12 ;;
            mos1u) evt=$(ls *_EMOS1_U*ImagingEvts.ds | head -n 1); pat=12 ;;
            mos2u) evt=$(ls *_EMOS2_U*ImagingEvts.ds | head -n 1); pat=12 ;;
            *) echo "WARN $obs: unknown prefix $inst" >&2; continue ;;
        esac
        filt="FLAG==0 && PI>=200 && PI<=10000 && PATTERN<=$pat"
        ftlist "$evt[EVENTS]" K < /dev/null > "$tmp/hdr"
        read -r sx sy sr <<< "$(circle "$src")"
        read -r bx by br <<< "$(circle "$bkg")"
        ftlist "$evt[EVENTS][$filt && regfilter(\"$src\")]" T columns="X,Y,CCDNR,RAWX,RAWY" rownum=no colheader=no < /dev/null > "$tmp/src"
        ftlist "$evt[EVENTS][$filt && regfilter(\"$bkg\")]" T columns="X,Y,CCDNR,RAWX,RAWY" rownum=no colheader=no < /dev/null > "$tmp/bkg"
        bccd=$(awk '{c[$3]++} END{for (k in c) if (c[k]>m) {m=c[k]; b=k}; print b+0}' "$tmp/bkg")
        ftlist "$evt[EVENTS][$filt && CCDNR==$bccd]" T columns="X,Y,CCDNR" rownum=no colheader=no < /dev/null > "$tmp/ccd"

        awk -v obs="$obs" -v inst="$inst" -v evt="${evt%%_ImagingEvts.ds}" -v mode="$(key SUBMODE)" \
            -v sx="$sx" -v sy="$sy" -v sr="$sr" -v bx="$bx" -v by="$by" -v br="$br" \
            -v ra0="$(key REFXCRVL)" -v de0="$(key REFYCRVL)" -v px0="$(key REFXCRPX)" -v py0="$(key REFYCRPX)" \
            -v dx="$(key REFXCDLT)" -v dy="$(key REFYCDLT)" -v ran="$(key RA_NOM)" -v den="$(key DEC_NOM)" \
            -v fsrc="$tmp/src" -v fbkg="$tmp/bkg" -v fccd="$tmp/ccd" '
        function mode_of(arr, n,   k, m, b) { m = -1; for (k in arr) if (arr[k] > m) { m = arr[k]; b = k }; MODEFRAC = (n > 0 ? m / n : 0); return b + 0 }
        function median(a, n,   i, j, t) { for (i = 2; i <= n; i++) { t = a[i]; for (j = i - 1; j >= 1 && a[j] > t; j--) a[j+1] = a[j]; a[j+1] = t }; return n ? (n % 2 ? a[(n+1)/2] : (a[n/2] + a[n/2+1]) / 2) : 0 }
        BEGIN {
            pi = atan2(0, -1); d2r = pi / 180; as = 0.05
            # boresight -> physical X/Y (gnomonic projection about REFXCRVL/REFYCRVL)
            a = (ran - ra0) * d2r; d = den * d2r; d0 = de0 * d2r
            cc = sin(d0) * sin(d) + cos(d0) * cos(d) * cos(a)
            xi = cos(d) * sin(a) / cc; eta = (cos(d0) * sin(d) - sin(d0) * cos(d) * cos(a)) / cc
            bsx = px0 + xi / d2r / dx; bsy = py0 + eta / d2r / dy

            while ((getline line < fsrc) > 0) { split(line, f); ns++; csrc[f[3]]++; mx += f[1]; my += f[2]; srx += f[4]; sry += f[5] }
            sccd = mode_of(csrc, ns); sfrac = MODEFRAC
            while ((getline line < fbkg) > 0) { split(line, f); nb++; cbkg[f[3]]++; bxs[nb] = f[1]; bys[nb] = f[2]; brx += f[4]; bry += f[5] }
            bccd = mode_of(cbkg, nb); bfrac = MODEFRAC; nccd = 0; for (k in cbkg) nccd++

            # typical density on the bkg CCD: median of 40" cells, dropping partial/edge cells
            cs = 800
            while ((getline line < fccd) > 0) { split(line, f); g[int(f[1] / cs) "," int(f[2] / cs)]++ }
            n1 = 0; for (k in g) v1[++n1] = g[k]; m0 = median(v1, n1)
            n2 = 0; for (k in g) if (g[k] > 0.5 * m0) v2[++n2] = g[k]; m1 = median(v2, n2)
            ccd_dens = m1 / (cs * cs); bkg_dens = nb / (pi * br * br)

            # hot spot: 10" cells fully inside the bkg circle
            hc = 200; nh = 0; hs = 0
            for (i = -int(br / hc) - 1; i <= int(br / hc); i++) for (j = -int(br / hc) - 1; j <= int(br / hc); j++) {
                ok = 1; for (u = 0; u <= 1; u++) for (w = 0; w <= 1; w++) if (((i + u) * hc)^2 + ((j + w) * hc)^2 > br * br) ok = 0
                if (ok) { cell[i "," j] = 0; nh++ }
            }
            for (e = 1; e <= nb; e++) { k = int((bxs[e] - bx) / hc - ((bxs[e] - bx) < 0)) "," int((bys[e] - by) / hc - ((bys[e] - by) < 0)); if (k in cell) cell[k]++ }
            tot = 0; mxc = 0; for (k in cell) { tot += cell[k]; if (cell[k] > mxc) mxc = cell[k] }
            # false-alarm probability of the brightest cell: ncell * P(Poisson(mean) >= max)
            mean = (nh ? tot / nh : 0); hs = 1
            if (mean > 0) {
                t = exp(-mean); for (k = 1; k <= mxc; k++) t *= mean / k
                tail = 0; for (k = mxc; k <= mxc + 300; k++) { tail += t; t *= mean / (k + 1) }
                hs = nh * tail; if (hs > 1) hs = 1
            }

            dist = sqrt((bx - sx)^2 + (by - sy)^2)
            pa = atan2(-(bx - sx), (by - sy)) / d2r; if (pa < 0) pa += 360       # east of north; sky X grows westward
            offs = sqrt((sx - bsx)^2 + (sy - bsy)^2) * as / 60; offb = sqrt((bx - bsx)^2 + (by - bsy)^2) * as / 60
            cen = (ns ? sqrt((mx / ns - sx)^2 + (my / ns - sy)^2) * as : -1)

            printf "%s\t%s\t%s\t%s\t%d\t%.3f\t%d\t%.3f\t%d\t%.1f\t%.1f\t%.2f\t%.1f\t%.2f\t%.0f\t%.2f\t%.2f\t%d\t%d\t%.2f\t%.2g\t%d\t%.1f\t%s\n", \
                obs, inst, evt, mode, sccd, sfrac, bccd, bfrac, nccd, sr * as, br * as, br / sr, dist * as, dist / sr, pa, offs, offb, ns, nb, \
                (ccd_dens > 0 ? bkg_dens / ccd_dens : -1), hs, nh, cen, (ns && nb ? sprintf("%.1f\t%.1f", brx / nb - srx / ns, bry / nb - sry / ns) : "-\t-")
        }'
    done
done
rm -rf "$tmp"
