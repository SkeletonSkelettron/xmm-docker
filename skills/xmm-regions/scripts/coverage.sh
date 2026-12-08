#!/usr/bin/env bash
# Usage: coverage.sh DATADIR > coverage.tsv
# Fraction of each src/bkg circle that lies on the active area (CCD or readout window) of the CCD
# holding most of its events. The sky->DET transform is a linear fit to that CCD's events; the active
# area is the DETX/DETY box between the 0.05% and 99.95% quantiles of those events.
. "$(dirname "$0")/ftenv.sh"
data=$(cd "$1" && pwd)
tmp=$(mktemp -d)

circle() { sed -n 's/^circle(\([^,]*\),\([^,]*\),\([^)]*\)).*/\1 \2 \3/p' "$1" | head -n 1; }

printf 'obs\tinst\tregion\tccd\tcov_frac\tmin_edge_dist_as\n'
for dir in "$data"/[0-9]*/; do
    obs=$(basename "$dir")
    cd "$dir" || continue
    for reg in *_src_$obs.reg *_bkg_$obs.reg; do
        [ -e "$reg" ] || continue
        inst=${reg%_$obs.reg}; inst=${inst%_*}
        case $inst in
            pn)    evt=$(ls *_EPN_*ImagingEvts.ds | head -n 1) ;;
            mos1)  evt=$(ls *_EMOS1_S*ImagingEvts.ds | head -n 1) ;;
            mos2)  evt=$(ls *_EMOS2_S*ImagingEvts.ds | head -n 1) ;;
            mos1u) evt=$(ls *_EMOS1_U*ImagingEvts.ds | head -n 1) ;;
            mos2u) evt=$(ls *_EMOS2_U*ImagingEvts.ds | head -n 1) ;;
            *) continue ;;
        esac
        read -r cx cy cr <<< "$(circle "$reg")"
        ccd=$(ftlist "$evt[EVENTS][PI>=200 && regfilter(\"$reg\")]" T columns="CCDNR" rownum=no colheader=no < /dev/null |
              awk '{c[$1]++} END{for (k in c) if (c[k]>m) {m=c[k]; b=k}; print b+0}')
        ftlist "$evt[EVENTS][PI>=200 && CCDNR==$ccd && !ISNULL(X) && !ISNULL(Y)]" T columns="X,Y,DETX,DETY" rownum=no colheader=no < /dev/null > "$tmp/ev"
        awk -v obs="$obs" -v inst="$inst" -v reg="${reg%_$obs.reg}" -v ccd="$ccd" -v cx="$cx" -v cy="$cy" -v cr="$cr" '
        function solve3(A, b, x,   i, j, k, f, t) {   # Gaussian elimination, A 3x3, in place
            for (i = 1; i <= 3; i++) { for (k = i + 1; k <= 3; k++) { f = A[k,i] / A[i,i]; for (j = i; j <= 3; j++) A[k,j] -= f * A[i,j]; b[k] -= f * b[i] } }
            for (i = 3; i >= 1; i--) { t = b[i]; for (j = i + 1; j <= 3; j++) t -= A[i,j] * x[j]; x[i] = t / A[i,i] }
        }
        function quant(h, n, q,   k, s, lo, hi) { lo = 1e18; hi = -1e18; for (k in h) { if (k + 0 < lo) lo = k + 0; if (k + 0 > hi) hi = k + 0 }
            s = 0; for (k = lo; k <= hi; k++) { s += h[k]; if (s >= q * n) return k }; return hi }
        { n++; X[n] = $1 - cx; Y[n] = $2 - cy; DX[n] = $3; DY[n] = $4 }
        END {
            for (i = 1; i <= n; i++) {
                v[1] = X[i]; v[2] = Y[i]; v[3] = 1
                for (a = 1; a <= 3; a++) { for (b = 1; b <= 3; b++) M[a,b] += v[a] * v[b]; rx[a] += v[a] * DX[i]; ry[a] += v[a] * DY[i] }
                hx[int(DX[i] / 20)]++; hy[int(DY[i] / 20)]++
            }
            for (a = 1; a <= 3; a++) for (b = 1; b <= 3; b++) { M1[a,b] = M[a,b]; M2[a,b] = M[a,b] }
            solve3(M1, rx, px); solve3(M2, ry, py)
            x0 = quant(hx, n, 0.0005) * 20; x1 = (quant(hx, n, 0.9995) + 1) * 20
            y0 = quant(hy, n, 0.0005) * 20; y1 = (quant(hy, n, 0.9995) + 1) * 20
            # grid-sample the circle
            st = cr / 40; tot = 0; inn = 0
            for (u = -cr; u <= cr; u += st) for (w = -cr; w <= cr; w += st) {
                if (u * u + w * w > cr * cr) continue
                tot++; dx = px[1] * u + px[2] * w + px[3]; dy = py[1] * u + py[2] * w + py[3]
                if (dx >= x0 && dx <= x1 && dy >= y0 && dy <= y1) inn++
            }
            # distance (arcsec) from circle centre to nearest edge of the active box, in DET units (0.05")
            dcx = px[3]; dcy = py[3]; e = dcx - x0; if (x1 - dcx < e) e = x1 - dcx; if (dcy - y0 < e) e = dcy - y0; if (y1 - dcy < e) e = y1 - dcy
            printf "%s\t%s\t%s\t%d\t%.3f\t%.1f\n", obs, inst, reg, ccd, (tot ? inn / tot : 0), e * 0.05
        }' "$tmp/ev"
    done
done
rm -rf "$tmp"
