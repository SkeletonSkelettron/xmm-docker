#!/usr/bin/env bash
# Usage: auto_regions.sh DATADIR OUTDIR [RULES.tsv] > compare.tsv
# Builds src/bkg circles for every *ImagingEvts.ds in DATADIR/<obsid>/ from the rules found in the
# hand-made regions, writes them as ds9 regions to OUTDIR/<obsid>/<inst>_{src,bkg}_<obsid>.reg, and compares
# them with DATADIR/<obsid>/<inst>_{src,bkg}_<obsid>.reg where those exist.
# Rules per SUBMODE and pn/mos come from RULES.tsv (default: default_rules.tsv next to this script;
# derive_rules.sh makes one from analyze_regions.sh output). Radii and distances in arcsec:
#   src: radius SR, centred on the event centroid around RA_OBJ/DEC_OBJ
#   bkg: radius BR, on the src CCD and fully inside its active area (CCD or readout window),
#        centre distance as close as possible to DT within [DMIN, DMAX] (ties: farthest from the edge), no significant excess
#        over the CCD's typical level (Poisson p >= 0.01) and no 10" hot spot (FAP >= 0.05)
#        typical level: mean of 20" cells fully on the active area, outside 3 SR of the src, without source cells
#   bkg for pn, after ESA's advice for point sources (XMM-SOC-CAL-TN-0018): the same distance from the readout edge
#        as the src (same RAWY: its low-energy noise depends on it) but none of the src columns (RAWX: they hold the
#        out-of-time events). So RAWY comes first (within 2 pixels; the nearest possible row if that fails, with a
#        WARN), then the distance. The target distance is BR + 50" in every mode instead of DT: the near edge of the
#        bkg is 50" from the src, beyond most of its PSF, but no farther, because the noise also differs between
#        columns. DMIN is lowered to BR + 2 SR if that is smaller, because the CCD is only 64 columns (4.4') wide;
#        1.5 pixels stay free at the edges; the typical level is that of the same rows (within 15 pixels).
#        d_rawx, d_rawy in the output: bkg minus src centre in pixels.
# Events: FLAG==0, PI 200-10000, PATTERN<=4 (pn) / <=12 (MOS), X/Y not NULL (no attitude). 1 physical pixel = 0.05".
here=$(cd "$(dirname "$0")" && pwd)
. "$here/ftenv.sh"
data=$(cd "$1" && pwd); out=$(mkdir -p "$2" && cd "$2" && pwd)
rules=$(cd "$(dirname "${3:-$here/default_rules.tsv}")" && pwd)/$(basename "${3:-$here/default_rules.tsv}")
[ -r "$rules" ] || { echo "rules file not found: $rules" >&2; exit 1; }
tmp=$(mktemp -d)

rule_for() {   # MODE INST -> "SR BR DT DMIN DMAX" (inst pn / mos1 / mos2u ... -> pn or mos)
    local cls=pn; case $2 in mos*) cls=mos ;; esac
    awk -v m="$1" -v c="$cls" '!/^#/ && $1 == m && $2 == c {print $3, $4, $5, $6, $7; exit}' "$rules"
}

circle() { [ -e "$1" ] && sed -n 's/^circle(\([^,]*\),\([^,]*\),\([^)]*\)).*/\1 \2 \3/p' "$1" | head -n 1; }
key() { awk -v k="$1" '{n = substr($0, 1, 8); gsub(/ /, "", n)} n == k {sub(/^[^=]*= */, ""); sub(/ *\/.*/, ""); gsub(/[\x27 ]/, ""); print; exit}' "$tmp/hdr"; }

printf 'obs\tinst\tmode\tsrc_off_as\tsr_user\tsr_auto\tbkg_off_as\tbr_user\tbr_auto\td_user\td_auto\tdens_user\tdens_auto\tdens_ratio\tnet_user\tnet_usrc_abkg\tnet_auto\tbkg_p\tbkg_fap\tn_cand\td_rawx\td_rawy\n'
for dir in "$data"/[0-9]*/; do
    obs=$(basename "$dir")
    cd "$dir" || continue
    mkdir -p "$out/$obs"
    for evt in *ImagingEvts.ds; do
        case $evt in
            *_EPN_*)    inst=pn;    pat=4 ;;
            *_EMOS1_S*) inst=mos1;  pat=12 ;;
            *_EMOS1_U*) inst=mos1u; pat=12 ;;
            *_EMOS2_S*) inst=mos2;  pat=12 ;;
            *_EMOS2_U*) inst=mos2u; pat=12 ;;
            *) continue ;;
        esac
        ftlist "$evt[EVENTS]" K < /dev/null > "$tmp/hdr"
        mode=$(key SUBMODE)
        rule=$(rule_for "$mode" "$inst")
        [ -n "$rule" ] || { echo "WARN $obs $inst: no rule for mode $mode in $rules" >&2; continue; }
        read -r ox oy <<< "$(awk -v ra0="$(key REFXCRVL)" -v de0="$(key REFYCRVL)" -v px0="$(key REFXCRPX)" -v py0="$(key REFYCRPX)" \
            -v dx="$(key REFXCDLT)" -v dy="$(key REFYCDLT)" -v ra="$(key RA_OBJ)" -v de="$(key DEC_OBJ)" 'BEGIN {
            r = atan2(0, -1) / 180; a = (ra - ra0) * r; d = de * r; d0 = de0 * r
            cc = sin(d0) * sin(d) + cos(d0) * cos(d) * cos(a)
            printf "%.1f %.1f\n", px0 + cos(d) * sin(a) / cc / r / dx, py0 + (cos(d0) * sin(d) - sin(d0) * cos(d) * cos(a)) / cc / r / dy }')"
        ccd=$(ftlist "$evt[EVENTS][PI>=200 && circle($ox,$oy,400,X,Y)]" T columns="CCDNR" rownum=no colheader=no < /dev/null |
              awk '{c[$1]++} END{for (k in c) if (c[k]>m) {m=c[k]; b=k}; print b+0}')
        ftlist "$evt[EVENTS][PI>=200 && PI<=10000 && CCDNR==$ccd && !ISNULL(X) && !ISNULL(Y)]" T columns="X,Y,DETX,DETY,FLAG,PATTERN,RAWX,RAWY" rownum=no colheader=no < /dev/null > "$tmp/ev"
        us=$(circle "${inst}_src_$obs.reg"); ub=$(circle "${inst}_bkg_$obs.reg")

        awk -v obs="$obs" -v inst="$inst" -v mode="$mode" -v pat="$pat" -v rule="$rule" -v ox="$ox" -v oy="$oy" \
            -v us="$us" -v ub="$ub" -v fsrc="$out/$obs/${inst}_src_$obs.reg" -v fbkg="$out/$obs/${inst}_bkg_$obs.reg" '
        function flo(x) { return (x >= 0 || x == int(x)) ? int(x) : int(x) - 1 }
        function erfc_(x,   t, y) {   # Abramowitz & Stegun 7.1.26
            if (x < 0) return 2 - erfc_(-x)
            t = 1 / (1 + 0.3275911 * x)
            y = t * (0.254829592 + t * (-0.284496736 + t * (1.421413741 + t * (-1.453152027 + t * 1.061405429))))
            return y * exp(-x * x)
        }
        function ptail(m, k,   t, i, s) {   # P(N >= k), N ~ Poisson(m); normal approximation above m = 50
            if (k <= 0) return 1
            if (m > 50) return 0.5 * erfc_((k - 0.5 - m) / sqrt(m) / sqrt(2))
            t = exp(-m); s = 0; for (i = 0; i < k; i++) { s += t; t *= m / (i + 1) }
            return (1 - s < 0 ? 0 : 1 - s)
        }
        function solve3(A, b, x,   i, j, k, f, t) {
            for (i = 1; i <= 3; i++) for (k = i + 1; k <= 3; k++) { f = A[k,i] / A[i,i]; for (j = i; j <= 3; j++) A[k,j] -= f * A[i,j]; b[k] -= f * b[i] }
            for (i = 3; i >= 1; i--) { t = b[i]; for (j = i + 1; j <= 3; j++) t -= A[i,j] * x[j]; x[i] = t / A[i,i] }
        }
        function quant(h, q,   k, s, lo, hi) { lo = 1e18; hi = -1e18; for (k in h) { if (k + 0 < lo) lo = k + 0; if (k + 0 > hi) hi = k + 0 }
            s = 0; for (k = lo; k <= hi; k++) { s += h[k]; if (s >= q * n) return k }; return hi }
        function median(a, m,   i, j, t) { for (i = 2; i <= m; i++) { t = a[i]; for (j = i - 1; j >= 1 && a[j] > t; j--) a[j+1] = a[j]; a[j+1] = t }
            return m ? (m % 2 ? a[(m+1)/2] : (a[m/2] + a[m/2+1]) / 2) : 0 }
        function count(x, y, r,   i, c) { c = 0; for (i = 1; i <= n; i++) if (good[i] && (X[i] - x)^2 + (Y[i] - y)^2 <= r * r) c++; return c }
        function gridcount(u, w, r,   i, j, c, i0, i1, j0, j1) {   # 2" grid approximation, offsets from the src centre
            c = 0; i0 = flo((u - r) / g); i1 = flo((u + r) / g); j0 = flo((w - r) / g); j1 = flo((w + r) / g)
            for (i = i0; i <= i1; i++) for (j = j0; j <= j1; j++) if (((i + 0.5) * g - u)^2 + ((j + 0.5) * g - w)^2 <= r * r && (i, j) in G) c += G[i, j]
            return c
        }
        function hotfap(u, w, r,   i, j, a, b, nc, tot, mx, c, h) {   # 10" cells (5x5 grid cells) fully inside the circle
            nc = 0; tot = 0; mx = 0; h = 5 * g
            for (i = flo((u - r) / h); i <= flo((u + r) / h); i++) for (j = flo((w - r) / h); j <= flo((w + r) / h); j++) {
                if ((i * h - u)^2 + (j * h - w)^2 > r * r || ((i + 1) * h - u)^2 + (j * h - w)^2 > r * r || \
                    (i * h - u)^2 + ((j + 1) * h - w)^2 > r * r || ((i + 1) * h - u)^2 + ((j + 1) * h - w)^2 > r * r) continue
                c = 0; for (a = 0; a < 5; a++) for (b = 0; b < 5; b++) if ((5 * i + a, 5 * j + b) in G) c += G[5 * i + a, 5 * j + b]
                nc++; tot += c; if (c > mx) mx = c
            }
            if (nc == 0 || tot == 0) return 1
            c = nc * ptail(tot / nc, mx); return (c > 1 ? 1 : c)
        }
        { n++; X[n] = $1; Y[n] = $2; DX[n] = $3; DY[n] = $4; good[n] = ($5 == 0 && $6 <= pat); RX[n] = $7; RY[n] = $8 }
        END {
            as = 0.05; pi = atan2(0, -1); split(rule, R, " "); SR = R[1] / as; BR = R[2] / as; DT = R[3] / as; DMIN = R[4] / as; DMAX = R[5] / as
            ispn = (inst == "pn"); pix = 4.1 / as; edge = (ispn ? 1.5 * pix : 20)   # free margin at the edges: 1", pn 1.5 pixels

            # src: iterate the centroid inside SR, starting at RA_OBJ/DEC_OBJ
            cx = ox; cy = oy
            for (it = 0; it < 6; it++) { sx = 0; sy = 0; c = 0
                for (i = 1; i <= n; i++) if (good[i] && (X[i] - cx)^2 + (Y[i] - cy)^2 <= SR * SR) { sx += X[i]; sy += Y[i]; c++ }
                if (c) { cx = sx / c; cy = sy / c } }

            # sky -> DET linear fit and the active box of the CCD (all events, any flag)
            for (i = 1; i <= n; i++) {
                v[1] = X[i] - cx; v[2] = Y[i] - cy; v[3] = 1
                for (a = 1; a <= 3; a++) { for (b = 1; b <= 3; b++) M[a,b] += v[a] * v[b]; rx[a] += v[a] * DX[i]; ry[a] += v[a] * DY[i]; rc[a] += v[a] * RX[i]; rr[a] += v[a] * RY[i] }
                hx[int(DX[i] / 20)]++; hy[int(DY[i] / 20)]++
            }
            for (a = 1; a <= 3; a++) for (b = 1; b <= 3; b++) { M1[a,b] = M[a,b]; M2[a,b] = M[a,b]; M3[a,b] = M[a,b]; M4[a,b] = M[a,b] }
            solve3(M1, rx, px); solve3(M2, ry, py)
            if (ispn) { solve3(M3, rc, qx); solve3(M4, rr, qy); det = qx[1] * qy[2] - qx[2] * qy[1] }   # sky -> RAWX, RAWY
            x0 = quant(hx, 0.0005) * 20; x1 = (quant(hx, 0.9995) + 1) * 20; y0 = quant(hy, 0.0005) * 20; y1 = (quant(hy, 0.9995) + 1) * 20

            # 2" grid of good events; typical density from 20" cells fully on the active area, away from the src
            # (3 SR), empty cells included, cells with an obvious source dropped
            g = 40; tc = 400; ulo = 1e9; uhi = -1e9; wlo = 1e9; whi = -1e9
            for (i = 1; i <= n; i++) {
                u = X[i] - cx; w = Y[i] - cy; if (u < ulo) ulo = u; if (u > uhi) uhi = u; if (w < wlo) wlo = w; if (w > whi) whi = w
                if (good[i]) { G[flo(u / g), flo(w / g)]++; C20[flo(u / tc), flo(w / tc)]++ }
            }
            m1 = 0
            for (i = flo(ulo / tc); i <= flo(uhi / tc); i++) for (j = flo(wlo / tc); j <= flo(whi / tc); j++) {
                if (((i + 0.5) * tc)^2 + ((j + 0.5) * tc)^2 < (3 * SR)^2) continue
                ok = 1; for (a = 0; a <= 1; a++) for (b = 0; b <= 1; b++) {
                    ddx = px[1] * (i + a) * tc + px[2] * (j + b) * tc + px[3]; ddy = py[1] * (i + a) * tc + py[2] * (j + b) * tc + py[3]
                    if (ddx < x0 || ddx > x1 || ddy < y0 || ddy > y1) ok = 0 }
                if (!ok) continue
                v1[++m1] = ((i, j) in C20 ? C20[i, j] : 0)
                if (ispn) { t = qy[1] * (i + 0.5) * tc + qy[2] * (j + 0.5) * tc; if (t >= -15 && t <= 15) vr[++mr] = v1[m1] }
            }
            if (mr >= 8) { m1 = mr; for (k = 1; k <= mr; k++) v1[k] = vr[k] }   # pn: the rows of the src only
            for (k = 1; k <= m1; k++) v2[k] = v1[k]; med0 = median(v2, m1)
            s = 0; m2 = 0; for (k = 1; k <= m1; k++) if (v1[k] <= med0 + 4 * sqrt(med0) + 3) { s += v1[k]; m2++ }
            typ = (m2 ? s / m2 / (tc * tc) : 0)

            # bkg candidates for pn: every half column and every row, no src column, fully inside the box
            nc = 0; if (ispn) { DT = BR + 50 / as; if (BR + 2 * SR < DMIN) DMIN = BR + 2 * SR }
            if (ispn) for (r = -199; r <= 199; r++) for (c = -63; c <= 63; c += 0.5) {
                if ((c < 0 ? -c : c) * pix < BR + SR + pix) continue
                u = (qy[2] * c - qx[2] * r) / det; w = (qx[1] * r - qy[1] * c) / det; d = sqrt(u * u + w * w)
                if (d < DMIN || d > DMAX) continue
                ddx = px[1] * u + px[2] * w + px[3]; ddy = py[1] * u + py[2] * w + py[3]
                if (ddx - BR - edge < x0 || ddx + BR + edge > x1 || ddy - BR - edge < y0 || ddy + BR + edge > y1) continue
                nc++; CU[nc] = u; CW[nc] = w; CD[nc] = d; CN[nc] = gridcount(u, w, BR); CX[nc] = c; CY[nc] = r
                mg = ddx - BR - x0; if (x1 - ddx - BR < mg) mg = x1 - ddx - BR; if (ddy - BR - y0 < mg) mg = ddy - BR - y0; if (y1 - ddy - BR < mg) mg = y1 - ddy - BR
                # geometry only: the row first (0-2 pixels off count as the same), then as for MOS
                CK[nc] = int((r < 0 ? -r : r) / 3) * 1e10 + int((d > DT ? d - DT : DT - d) / 80) * 1e7 + (1e6 - mg)
            }
            # bkg candidates for MOS: every 5 deg, every 2" in [DMIN, DMAX], fully inside the box with a 1" margin
            if (!ispn) for (ang = 0; ang < 360; ang += 5) for (d = DMIN; d <= DMAX + 1e-6; d += 40) {
                u = d * cos(ang * pi / 180); w = d * sin(ang * pi / 180)
                ddx = px[1] * u + px[2] * w + px[3]; ddy = py[1] * u + py[2] * w + py[3]
                if (ddx - BR - edge < x0 || ddx + BR + edge > x1 || ddy - BR - edge < y0 || ddy + BR + edge > y1) continue
                nc++; CU[nc] = u; CW[nc] = w; CD[nc] = d; CN[nc] = gridcount(u, w, BR)
                # geometry only, so the counts do not bias the choice: closest to DT (4" steps), then farthest from the box edge
                mg = ddx - BR - x0; if (x1 - ddx - BR < mg) mg = x1 - ddx - BR; if (ddy - BR - y0 < mg) mg = ddy - BR - y0; if (y1 - ddy - BR < mg) mg = y1 - ddy - BR
                CK[nc] = int((d > DT ? d - DT : DT - d) / 80) * 1e7 + (1e6 - mg)
            }
            # take the best candidate that passes the excess and hot-spot tests
            best = 0
            for (tries = 0; tries < nc && !best; tries++) {
                b = 0; for (k = 1; k <= nc; k++) if (!(k in done) && (b == 0 || CK[k] < CK[b])) b = k
                done[b] = 1
                p = ptail(typ * pi * BR * BR, CN[b]); f = hotfap(CU[b], CW[b], BR)
                if (p >= 0.01 && f >= 0.05) { best = b; bp = p; bf = f }
                if (p > maxp) { maxp = p; maxpn = CN[b] }; if (f > maxf) maxf = f
            }
            if (!best) printf "WARN %s %s: no bkg among %d candidates (expected %.1f counts, max p %.3g at %d counts, max FAP %.3g)\n", \
                obs, inst, nc, typ * pi * BR * BR, maxp, maxpn, maxf > "/dev/stderr"
            raw = (best && ispn ? sprintf("%.1f\t%d", CX[best], CY[best]) : "-\t-")
            if (best && ispn && (CY[best] > 2 || CY[best] < -2)) printf "WARN %s %s: bkg is %d pixels off the RAWY of the src (no valid place nearer)\n", obs, inst, CY[best] > "/dev/stderr"

            hdr = "# Region file format: DS9 version 4.1\nglobal color=cyan dashlist=8 3 width=1 font=\"helvetica 10 normal roman\" select=1 highlite=1 dash=0 fixed=0 edit=1 move=1 delete=1 include=1 source=1\nphysical\n"
            printf "%scircle(%.1f,%.1f,%.2f)\n", hdr, cx, cy, SR > fsrc; close(fsrc)
            if (best) { bx = cx + CU[best]; by = cy + CW[best]; printf "%scircle(%.1f,%.1f,%.2f)\n", hdr, bx, by, BR > fbkg; close(fbkg) }

            # comparison with the hand-made circles (exact event counts)
            nsa = count(cx, cy, SR); nba = (best ? count(bx, by, BR) : -1)
            dens_a = (best ? nba / (pi * (BR * as)^2) * 3600 : -1)
            net_a = (best ? nsa - nba * (SR / BR)^2 : -1)
            if (split(us, S1, " ") == 3 && split(ub, B1, " ") == 3) {
                nsu = count(S1[1], S1[2], S1[3]); nbu = count(B1[1], B1[2], B1[3])
                dens_u = nbu / (pi * (B1[3] * as)^2) * 3600; net_u = nsu - nbu * (S1[3] / B1[3])^2
                net_ua = (best ? nsu - nba * (S1[3] / BR)^2 : -1)
                printf "%s\t%s\t%s\t%.1f\t%.1f\t%.1f\t%s\t%.1f\t%.1f\t%.1f\t%s\t%.1f\t%s\t%s\t%.1f\t%s\t%s\t%s\t%s\t%d\t%s\n", obs, inst, mode,
                    sqrt((cx - S1[1])^2 + (cy - S1[2])^2) * as, S1[3] * as, SR * as,
                    (best ? sprintf("%.1f", sqrt((bx - B1[1])^2 + (by - B1[2])^2) * as) : "-"), B1[3] * as, BR * as,
                    sqrt((B1[1] - S1[1])^2 + (B1[2] - S1[2])^2) * as, (best ? sprintf("%.1f", CD[best] * as) : "-"),
                    dens_u, (best ? sprintf("%.1f", dens_a) : "-"), (best && dens_u > 0 ? sprintf("%.2f", dens_a / dens_u) : "-"),
                    net_u, (best ? sprintf("%.1f", net_ua) : "-"), (best ? sprintf("%.1f", net_a) : "-"),
                    (best ? sprintf("%.3g", bp) : "-"), (best ? sprintf("%.3g", bf) : "-"), nc, raw
            } else
                printf "%s\t%s\t%s\t-\t-\t%.1f\t-\t-\t%.1f\t-\t%s\t-\t%s\t-\t-\t-\t%s\t%s\t%s\t%d\t%s\n", obs, inst, mode, SR * as, BR * as,
                    (best ? sprintf("%.1f", CD[best] * as) : "-"), (best ? sprintf("%.1f", dens_a) : "-"), (best ? sprintf("%.1f", net_a) : "-"),
                    (best ? sprintf("%.3g", bp) : "-"), (best ? sprintf("%.3g", bf) : "-"), nc, raw
        }' "$tmp/ev"
    done
done
rm -rf "$tmp"
