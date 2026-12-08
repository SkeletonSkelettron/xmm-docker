#!/usr/bin/env bash
# Usage: derive_rules.sh regions.tsv > rules.tsv
# Turns analyze_regions.sh output (hand-made regions) into auto_regions.sh rules: per SUBMODE and camera
# class (pn / mos), SR, BR and DT are the medians of src radius, bkg radius and src-bkg distance;
# DMIN/DMAX are 0.85 x the smallest and 1.1 x the largest distance seen.
awk -F'\t' '
function median(a, n,   i, j, t) { for (i = 2; i <= n; i++) { t = a[i]; for (j = i - 1; j >= 1 && a[j] > t; j--) a[j+1] = a[j]; a[j+1] = t }
    return n % 2 ? a[(n+1)/2] : (a[n/2] + a[n/2+1]) / 2 }
NR == 1 { for (i = 1; i <= NF; i++) col[$i] = i; next }
{
    g = $col["mode"] "\t" ($col["inst"] ~ /^mos/ ? "mos" : "pn"); n = ++cnt[g]
    sr[g, n] = $col["src_r_as"]; br[g, n] = $col["bkg_r_as"]; d[g, n] = $col["dist_as"]
    if (!(g in lo) || d[g, n] < lo[g]) lo[g] = d[g, n]; if (d[g, n] > hi[g]) hi[g] = d[g, n]
}
END {
    print "# SUBMODE\tclass\tSR\tBR\tDT\tDMIN\tDMAX   (arcsec; from " NR - 1 " hand-made src/bkg pairs)"
    for (g in cnt) {
        n = cnt[g]; for (i = 1; i <= n; i++) { a[i] = sr[g, i]; b[i] = br[g, i]; c[i] = d[g, i] }
        printf "%s\t%.0f\t%.0f\t%.0f\t%.0f\t%.0f\t# n=%d\n", g, median(a, n), median(b, n), median(c, n), 0.85 * lo[g], 1.1 * hi[g] + 0.5, n
    }
}' "$1"
