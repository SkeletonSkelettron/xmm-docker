# Usage: wish epic_spec_form.tcl CONFIG DATADIR
# Parameter form for epic_spec.sh: common settings (target, instruments, observations) and one tab each for
# pn, MOS1 and MOS2, with one frame per section of the user's scripts (xmm-pn-spectrum-lightcurves.sh,
# spmos1.sas, spmos2.sas). Opens with the values saved in CONFIG (or the defaults below) and no observation
# ticked. Run checks the values of the ticked instruments, writes CONFIG (TARGET=, INSTRUMENTS=, FOLDERS=,
# <inst>.<KEY>=VALUE) and exits 0; Cancel or closing the window exits 1.
# THRESHOLD is "auto" (chosen per exposure by auto_threshold.sh) or a number; LC_TIMEBIN is "auto" (chosen per
# observation by auto_timebin.sh, the same for all cameras) or a number.
# EPIC_FORM_AUTORUN=1 presses Run right away (for testing).
package require Tk

lassign $argv conf datadir
if {$conf eq "" || $datadir eq ""} { puts stderr "usage: epic_spec_form.tcl CONFIG DATADIR"; exit 2 }

set insts {pn mos1 mos2}
array set label {pn PN mos1 MOS1 mos2 MOS2}

# Defaults: pn from xmm-pn-spectrum-lightcurves.sh (mincounts 25 as the user asked), MOS from spmos1/2.sas.
set mos {
    SRCREGFILE       {$PREFIX_src_$OBSID.reg}
    BKGREGFILE       {$PREFIX_bkg_$OBSID.reg}
    EBAND            {(PI in [200:12000])}
    EVENT_PATTERN    {*EMOS@_S*ImagingEvts.ds}
    WITH_U           yes
    U_PATTERN        {*EMOS@_U*ImagingEvts.ds}
    BKGRATE_TIMEBIN  100
    BKGRATE_EXPR     {#XMMEA_EM && (PI>10000) && (PATTERN==0)}
    BKGRATE_PLOT     no
    THRESHOLD        auto
    GTI_EXPR         {RATE<=$THRESHOLD}
    FILTER_EXPR      {#XMMEA_EM && gti($PREFIX_bkggti_$OBSID.fits,TIME) && (PI>150)}
    FLTRATE_TIMEBIN  100
    FLTRATE_EXPR     {(PI>10000) && (PATTERN==0) && #XMMEA_EM}
    FLTRATE_PLOT     no
    LC_MAKE          yes
    LC_ENERGYCOL     PI
    LC_TIMEBIN       auto
    LC_EBAND         {(PI in [200:2000])}
    LC_SRC_EXPR      {#XMMEA_EM && (FLAG==0) && (PATTERN<=12) && $SRCREG && $LC_EBAND}
    LC_BKG_EXPR      {#XMMEA_EM && (FLAG==0) && (PATTERN<=12) && $BKGREG && $LC_EBAND}
    LC_ABSCORR       yes
    LC_PLOT          no
    SRC_ENERGYCOL    PI
    SRC_BINSIZE      5
    SRC_CHMIN        0
    SRC_CHMAX        11999
    SRC_EXPR         {#XMMEA_EM && (FLAG==0) && (PATTERN<=12) && $SRCREG && $EBAND}
    BKG_SAME         yes
    BKG_ENERGYCOL    PI
    BKG_BINSIZE      5
    BKG_CHMIN        0
    BKG_CHMAX        11999
    BKG_EXPR         {#XMMEA_EM && (FLAG==0) && (PATTERN<=12) && $BKGREG && $EBAND}
    DETMAPTYPE       psf
    PSFENERGY        2.0
    EXTENDED         no
    MODELEE          yes
    MINCOUNTS        25
    OVERSAMPLE       3
}
set defaults(pn) {
    SRCREGFILE       {$PREFIX_src_$OBSID.reg}
    BKGREGFILE       {$PREFIX_bkg_$OBSID.reg}
    EBAND            {(PI in [200:12000])}
    EVENT_PATTERN    {*EPN*ImagingEvts.ds}
    WITH_U           no
    U_PATTERN        {}
    BKGRATE_TIMEBIN  100
    BKGRATE_EXPR     {#XMMEA_EP && (PI>10000&&PI<12000) && (PATTERN<=4)}
    BKGRATE_PLOT     no
    THRESHOLD        auto
    GTI_EXPR         {RATE<=$THRESHOLD}
    FILTER_EXPR      {#XMMEA_EP && gti($PREFIX_bkggti_$OBSID.fits,TIME) && (PI>150)}
    FLTRATE_TIMEBIN  100
    FLTRATE_EXPR     {(PI in [10000:12000]) && (PATTERN<=4) && #XMMEA_EP}
    FLTRATE_PLOT     no
    LC_MAKE          yes
    LC_ENERGYCOL     PI
    LC_TIMEBIN       auto
    LC_EBAND         {(PI in [200:2000])}
    LC_SRC_EXPR      {#XMMEA_EP && (FLAG==0) && (PATTERN<=4) && $SRCREG && $LC_EBAND}
    LC_BKG_EXPR      {#XMMEA_EP && (FLAG==0) && (PATTERN<=4) && $BKGREG && $LC_EBAND}
    LC_ABSCORR       yes
    LC_PLOT          no
    SRC_ENERGYCOL    PI
    SRC_BINSIZE      5
    SRC_CHMIN        0
    SRC_CHMAX        20479
    SRC_EXPR         {#XMMEA_EP && (FLAG==0) && (PATTERN<=4) && $SRCREG && $EBAND}
    BKG_SAME         yes
    BKG_ENERGYCOL    PI
    BKG_BINSIZE      5
    BKG_CHMIN        0
    BKG_CHMAX        20479
    BKG_EXPR         {#XMMEA_EP && (FLAG==0) && (PATTERN<=4) && $BKGREG && $EBAND}
    DETMAPTYPE       psf
    PSFENERGY        1.0
    EXTENDED         no
    MODELEE          yes
    MINCOUNTS        25
    OVERSAMPLE       3
}
# Both MOS screen the background rate with PATTERN==0, as in ESA's thread and spmos2.sas (spmos1.sas had <=12)
set defaults(mos1) [string map {@ 1} $mos]
set defaults(mos2) [string map {@ 2} $mos]

set obslist [lsort [glob -nocomplain -tails -types d -directory $datadir {[0-9]*}]]
set ncpu 1; catch { set ncpu [exec nproc] }

proc load_defaults {} {
    global defaults v insts obslist sel run
    set v(TARGET) {}
    set v(JOBS) [expr {min(8, max(1, $::ncpu - 2))}]
    foreach i $insts { foreach {k d} $defaults($i) { set v($i,$k) $d }; set run($i) 1 }
    foreach o $obslist { set sel($o) 0 }
}
load_defaults
if {[file readable $conf]} {
    set fh [open $conf]
    while {[gets $fh line] >= 0} {
        if {![regexp {^([a-z0-9]+\.)?([A-Z_]+)=(.*)$} $line -> pfx k val]} continue
        set i [string trimright $pfx .]
        if {$i eq "" && $k in {TARGET JOBS}} { set v($k) $val
        } elseif {$i eq "" && $k eq "INSTRUMENTS"} { foreach j $insts { set run($j) [expr {$j in $val}] }
        } elseif {$i in $insts && [dict exists $defaults($i) $k]} { set v($i,$k) $val }
    }
    close $fh
}

#------- Window: common part, then one scrollable tab per instrument -------------
ttk::style theme use clam
wm title . "EPIC spectra and light curves"
wm protocol . WM_DELETE_WINDOW { exit 1 }
set bg [ttk::style lookup TFrame -background]
. configure -background $bg

ttk::label .top -padding {10 8 10 2} -justify left -wraplength 940 -text \
    "Parameters of the user's scripts, by section, one tab per instrument. Every product is named\
     <prefix>_<name>_<obsid>.<ext> (prefix pn, mos1, mos2, or mos1u/mos2u for unscheduled exposures). In\
     expressions and file names \$PREFIX and \$OBSID are those two; \$SRCREG and \$BKGREG are the circles from\
     the region files; \$EBAND, \$LC_EBAND and \$THRESHOLD are the values set in the tab. Grey notes give the\
     SAS default where it differs."

ttk::labelframe .com -text " Common " -padding {8 4 8 6}
ttk::label .com.tl -text "Target ID"
ttk::entry .com.te -textvariable v(TARGET) -width 14
ttk::label .com.th -text "optional; only printed in the log" -foreground gray35
ttk::label .com.jl -text "Parallel jobs"
ttk::spinbox .com.je -textvariable v(JOBS) -from 1 -to $ncpu -width 5
ttk::label .com.jh -text "observation folders processed at the same time ($ncpu CPU threads here); the SAS tasks themselves use one each" -foreground gray35
ttk::label .com.il -text "Instruments"
ttk::frame .com.inst
foreach i $insts { ttk::checkbutton .com.inst.$i -text $label($i) -variable run($i); pack .com.inst.$i -side left -padx {0 12} }
ttk::label .com.ol -text "Observations"
ttk::frame .com.obs
set n 0
foreach o $obslist {
    set t $o; if {[file exists [file join $datadir $o pn_$o.ds]]} { append t " ✓" }
    ttk::checkbutton .com.obs.c$n -text $t -variable sel($o)
    grid .com.obs.c$n -row [expr {$n / 5}] -column [expr {$n % 5}] -sticky w -padx {0 12}
    incr n
}
ttk::frame .com.obs.b
ttk::button .com.obs.b.all -text "All" -width 6 -command { foreach o $obslist { set sel($o) 1 } }
ttk::button .com.obs.b.none -text "None" -width 6 -command { foreach o $obslist { set sel($o) 0 } }
ttk::label .com.obs.b.n -text "✓ = already has pn_<obsid>.ds" -foreground gray35
pack .com.obs.b.all .com.obs.b.none .com.obs.b.n -side left -padx {0 6}
grid .com.obs.b -row [expr {($n + 4) / 5}] -column 0 -columnspan 5 -sticky w -pady {4 0}
grid .com.tl .com.te .com.th -sticky w -pady 2
grid .com.jl .com.je .com.jh -sticky w -pady 2
grid .com.il .com.inst - -sticky w -pady 2
grid .com.ol .com.obs - -sticky nw -pady 4
grid configure .com.tl .com.jl .com.il .com.ol -padx {0 10}
grid columnconfigure .com 2 -weight 1

ttk::notebook .nb
foreach i $insts {
    set t .nb.$i
    ttk::frame $t
    canvas $t.c -yscrollcommand [list $t.sb set] -highlightthickness 0 -background $bg
    ttk::scrollbar $t.sb -command [list $t.c yview]
    ttk::frame $t.c.f -padding 4
    $t.c create window 0 0 -anchor nw -window $t.c.f -tags inner
    bind $t.c.f <Configure> [list apply {{c} { $c configure -scrollregion [$c bbox all] }} $t.c]
    bind $t.c <Configure> [list apply {{c w} { $c itemconfigure inner -width $w }} $t.c %w]
    grid $t.c $t.sb -sticky nsew
    grid rowconfigure $t 0 -weight 1
    grid columnconfigure $t 0 -weight 1
    .nb add $t -text "  $label($i)  "
}
proc wheel {d} { set t [.nb select]; if {$t ne ""} { $t.c yview scroll $d units } }
foreach ev {<MouseWheel> <Button-4> <Button-5>} { bind TCombobox $ev {} }
bind all <Button-4> { wheel -3 }
bind all <Button-5> { wheel 3 }
bind all <MouseWheel> { wheel [expr {%D > 0 ? -3 : 3}] }

#------- Row helpers (parent frame, instrument) ----------------------------------
set nsec 0
proc section {parent title {note ""}} {
    global nsec row
    set f $parent.s[incr nsec]
    ttk::labelframe $f -text " $title " -padding {8 4 8 6}
    grid $f -sticky ew -padx 6 -pady 4
    grid columnconfigure $f 2 -weight 1
    set row 0
    if {$note ne ""} {
        ttk::label $f.note -text $note -foreground gray35 -wraplength 880 -justify left
        grid $f.note -row 0 -column 0 -columnspan 3 -sticky w -pady {0 2}
        incr row
    }
    return $f
}
proc place {f label w hint wide} {
    global row
    if {$label ne ""} { ttk::label $f.l$row -text $label; grid $f.l$row -row $row -column 0 -sticky w -padx {0 10} -pady 2 }
    if {$wide} {
        grid $w -row $row -column 1 -columnspan 2 -sticky ew -pady 2
    } else {
        grid $w -row $row -column 1 -sticky w -pady 2
        if {$hint ne ""} { ttk::label $f.h$row -text $hint -foreground gray35; grid $f.h$row -row $row -column 2 -sticky w -padx 10 }
    }
    incr row
}
proc field {f i label key {hint ""} {wide 0}} {
    global row widget
    set w $f.e$row
    ttk::entry $w -textvariable v($i,$key) -width [expr {$wide ? 86 : 12}]
    set widget($i,$key) $w
    place $f $label $w $hint $wide
}
proc choice {f i label key values {hint ""}} {
    global row widget
    set w $f.e$row
    ttk::combobox $w -textvariable v($i,$key) -values $values -state readonly -width 10
    set widget($i,$key) $w
    place $f $label $w $hint 0
}
proc combo {f i label key values {hint ""}} {   ;# a list of suggestions, but any value can be typed
    global row widget
    set w $f.e$row
    ttk::combobox $w -textvariable v($i,$key) -values $values -width 10
    set widget($i,$key) $w
    place $f $label $w $hint 0
}
proc check {f i text key {hint ""}} {
    global row widget
    set w $f.e$row
    ttk::checkbutton $w -text $text -variable v($i,$key) -onvalue yes -offvalue no
    set widget($i,$key) $w
    grid $w -row $row -column 0 -columnspan 2 -sticky w -pady 2
    if {$hint ne ""} { ttk::label $f.h$row -text $hint -foreground gray35; grid $f.h$row -row $row -column 2 -sticky w -padx 10 }
    incr row
}
proc note {f text} {
    global row
    ttk::label $f.n$row -text $text -foreground gray35
    grid $f.n$row -row $row -column 1 -columnspan 2 -sticky w
    incr row
}

#------- Sections, in the order of the scripts, for each instrument --------------
foreach i $insts {
    set p .nb.$i.c.f
    set P $i; set ismos [string match mos* $i]
    set f [section $p "General (Edit here)"]
    field $f $i "Source region file" SRCREGFILE "one circle, physical X,Y, in each folder"
    field $f $i "Background region file" BKGREGFILE "one circle, physical X,Y, in each folder"
    field $f $i "Event file" EVENT_PATTERN "pattern; must match one file per folder"
    if {$ismos} {
        check $f $i "Also the unscheduled exposure, as ${i}u" WITH_U "if a file matches the pattern below"
        field $f $i "Unscheduled event file" U_PATTERN "pattern"
    }
    field $f $i "Energy band (\$EBAND)" EBAND "" 1
    note $f "ESA recommends 200-12000 eV;  the script had [expr {$ismos ? {150-12000} : {150-15000}}]"

    set f [section $p "Filter periods of high background" "evselect: background rate light curve (${P}_bkgrate_<obsid>.fits)"]
    field $f $i "timebinsize" BKGRATE_TIMEBIN "s;  SAS default: 1"
    field $f $i "expression" BKGRATE_EXPR "" 1
    check $f $i "Plot background light curve (dsplot, waits until the plot is closed)" BKGRATE_PLOT

    set f [section $p "Generate GTI" "tabgtigen: good time intervals (${P}_bkggti_<obsid>.fits)"]
    set num [expr {$ismos ? 0.35 : 0.4}]
    combo $f $i "THRESHOLD" THRESHOLD [list auto $num] "auto = chosen for each observation from its background curve;  or a number in counts/s (the script had $num)"
    field $f $i "expression" GTI_EXPR "" 1

    set f [section $p "Filter event file with GTI" "evselect: filtered event list (${P}_flt_evt_<obsid>.fits)"]
    field $f $i "expression" FILTER_EXPR "" 1

    set f [section $p "Examine filtered file" "evselect: background rate after filtering (${P}_bkgrate_flt_<obsid>.fits)"]
    field $f $i "timebinsize" FLTRATE_TIMEBIN "s;  SAS default: 1"
    field $f $i "expression" FLTRATE_EXPR "" 1
    check $f $i "Plot filtered background light curve (dsplot, waits until the plot is closed)" FLTRATE_PLOT

    set f [section $p "Source and background light curves" \
        "evselect (${P}_src_lc_<obsid>.fits, ${P}_bkg_lc_<obsid>.fits), then epiclccorr (${P}_lc_corr_<obsid>.fits).\
         The pn script makes them; spmos1/2.sas do not, but the user wants them for MOS too (on by default)."]
    check $f $i "Make light curves" LC_MAKE
    choice $f $i "energycolumn" LC_ENERGYCOL {PI PHA} "SAS default: PHA"
    combo $f $i "timebinsize" LC_TIMEBIN {auto 100} "auto = at least 20 net counts per bin in pn, the same bin for all cameras;  or a number in s"
    field $f $i "Light-curve band (\$LC_EBAND)" LC_EBAND "" 1
    note $f "0.2-2 keV suits soft sources; raise it for a hard one.  \$EBAND here means the same band as in General"
    field $f $i "source expression" LC_SRC_EXPR "" 1
    field $f $i "background expression" LC_BKG_EXPR "" 1
    check $f $i "applyabsolutecorrections (epiclccorr)" LC_ABSCORR
    check $f $i "Plot corrected light curve (dsplot, waits until the plot is closed)" LC_PLOT

    set chmax [expr {$ismos ? "MOS: 11999;  SAS default: 11999" : "pn: 20479;  SAS default: 11999 (MOS)"}]
    set f [section $p "Create the source spectrum" "evselect: ${P}_spec_<obsid>.fits"]
    choice $f $i "energycolumn" SRC_ENERGYCOL {PI PHA} "SAS default: PHA"
    field $f $i "spectralbinsize" SRC_BINSIZE "SAS default: 5"
    field $f $i "specchannelmin" SRC_CHMIN "SAS default: 0"
    field $f $i "specchannelmax" SRC_CHMAX $chmax
    field $f $i "expression" SRC_EXPR "" 1

    set f [section $p "Create the background spectrum" "evselect: ${P}_bkg_spec_<obsid>.fits"]
    check $f $i "Same energycolumn, binning and channels as the source spectrum" BKG_SAME "specgroup needs matching channels"
    choice $f $i "energycolumn" BKG_ENERGYCOL {PI PHA} "SAS default: PHA"
    field $f $i "spectralbinsize" BKG_BINSIZE "SAS default: 5"
    field $f $i "specchannelmin" BKG_CHMIN "SAS default: 0"
    field $f $i "specchannelmax" BKG_CHMAX $chmax
    field $f $i "expression" BKG_EXPR "" 1

    section $p "Compute areas of source/background spectra" "backscale on both spectra, with badpixlocation=${P}_flt_evt_<obsid>.fits; no parameters"

    set f [section $p "Create response matrix and ancillary file" "rmfgen (${P}_<obsid>.rmf), arfgen (${P}_<obsid>.arf)"]
    choice $f $i "detmaptype" DETMAPTYPE {psf flat} "SAS default: flat"
    field $f $i "psfenergy" PSFENERGY [expr {$ismos ? "keV;  SAS default: 2.0 (spmos scripts leave it at that);  only with psf" : "keV;  SAS default: 2.0;  used only with detmaptype=psf"}]
    check $f $i "extendedsource" EXTENDED "SAS default: no"
    check $f $i "modelee" MODELEE "SAS default: yes"

    set f [section $p "Group the spectrum" "specgroup on ${P}_spec_<obsid>.fits with its background, RMF and ARF: ${P}_<obsid>.ds"]
    field $f $i "mincounts" MINCOUNTS "SAS default: 25"
    field $f $i "oversample" OVERSAMPLE [expr {$ismos ? "spmos scripts: 3;  empty = not passed" : "ESA's thread: 3;  empty = not passed (as in the pn script)"}]
}

#------- Background spectrum follows the source one; psfenergy only for psf ------
set syncing 0
proc sync {args} {
    global v widget insts syncing
    if {$syncing} return   ;# its own writes to v must not re-enter (that recursion blows up with three tabs)
    set syncing 1
    foreach i $insts {
        foreach k {ENERGYCOL BINSIZE CHMIN CHMAX} {
            if {$v($i,BKG_SAME) eq "yes"} {
                set v($i,BKG_$k) $v($i,SRC_$k)
                $widget($i,BKG_$k) state disabled
            } else {
                $widget($i,BKG_$k) state !disabled
            }
        }
        $widget($i,PSFENERGY) state [expr {$v($i,DETMAPTYPE) eq "psf" ? "!disabled" : "disabled"}]
        if {[info exists widget($i,U_PATTERN)]} { $widget($i,U_PATTERN) state [expr {$v($i,WITH_U) eq "yes" ? "!disabled" : "disabled"}] }
    }
    set syncing 0
}
trace add variable v write sync
sync

#------- Run / Cancel ------------------------------------------------------------
proc problem {msg} { tk_messageBox -parent . -icon error -title "Check the parameters" -message $msg; return -code return }
proc run_clicked {} {
    global v defaults conf obslist sel insts run label
    set v(TARGET) [string trim $v(TARGET)]
    if {![string is integer -strict $v(JOBS)] || $v(JOBS) < 1} { problem "Parallel jobs must be a whole number, at least 1." }
    set chosen {}
    foreach i $insts { if {$run($i)} { lappend chosen $i } }
    if {![llength $chosen]} { problem "No instrument is ticked." }
    foreach i $chosen {
        set L $label($i)
        foreach k [dict keys $defaults($i)] { set v($i,$k) [string trim $v($i,$k)] }
        foreach k {SRCREGFILE BKGREGFILE EVENT_PATTERN EBAND BKGRATE_EXPR GTI_EXPR FILTER_EXPR FLTRATE_EXPR SRC_EXPR BKG_EXPR} {
            if {$v($i,$k) eq ""} { problem "$L: $k is empty." }
        }
        if {$v($i,LC_MAKE) eq "yes"} {
            foreach k {LC_EBAND LC_SRC_EXPR LC_BKG_EXPR} { if {$v($i,$k) eq ""} { problem "$L: $k is empty." } }
        }
        foreach k {BKGRATE_TIMEBIN FLTRATE_TIMEBIN LC_TIMEBIN PSFENERGY} {
            if {$k eq "LC_TIMEBIN" && $v($i,$k) eq "auto"} continue
            if {![string is double -strict $v($i,$k)] || $v($i,$k) <= 0} { problem "$L: $k must be [expr {$k eq "LC_TIMEBIN" ? "auto or " : ""}]a positive number." }
        }
        if {$v($i,THRESHOLD) ne "auto" && (![string is double -strict $v($i,THRESHOLD)] || $v($i,THRESHOLD) <= 0)} {
            problem "$L: THRESHOLD must be auto or a positive number."
        }
        if {$v($i,THRESHOLD) eq "auto" && [string first {$THRESHOLD} $v($i,GTI_EXPR)] < 0} {
            problem "$L: THRESHOLD is auto, but the GTI expression does not use \$THRESHOLD."
        }
        foreach s {SRC BKG} {
            foreach k {BINSIZE CHMIN CHMAX} {
                if {![string is integer -strict $v($i,${s}_$k)] || $v($i,${s}_$k) < 0} { problem "$L: ${s}_$k must be a whole number." }
            }
            if {$v($i,${s}_BINSIZE) < 1} { problem "$L: ${s}_BINSIZE must be at least 1." }
            if {$v($i,${s}_CHMAX) <= $v($i,${s}_CHMIN)} { problem "$L: ${s}_CHMAX must be above ${s}_CHMIN." }
        }
        if {![string is integer -strict $v($i,MINCOUNTS)] || $v($i,MINCOUNTS) < 1} { problem "$L: mincounts must be a whole number, at least 1." }
        if {$v($i,OVERSAMPLE) ne "" && (![string is double -strict $v($i,OVERSAMPLE)] || $v($i,OVERSAMPLE) <= 0)} { problem "$L: oversample must be empty or a positive number." }
    }
    set folders {}
    foreach o $obslist { if {$sel($o)} { lappend folders $o } }
    if {![llength $folders]} { problem "No observation is selected." }

    set fh [open $conf w]
    puts $fh "# epic_spec.sh parameters, from epic_spec_form.tcl, [clock format [clock seconds] -format {%Y-%m-%d %H:%M}]"
    puts $fh "TARGET=$v(TARGET)"
    puts $fh "INSTRUMENTS=[join $chosen { }]"
    puts $fh "JOBS=$v(JOBS)"
    puts $fh "FOLDERS=[join $folders { }]"
    foreach i $insts { foreach k [dict keys $defaults($i)] { puts $fh "$i.$k=$v($i,$k)" } }
    close $fh
    exit 0
}

ttk::frame .b -padding {10 6 10 10}
ttk::button .b.reset -text "Reset to defaults" -command { load_defaults; sync }
ttk::button .b.cancel -text "Cancel" -command { exit 1 }
ttk::button .b.run -text "Run" -default active -command run_clicked
pack .b.reset -side left
pack .b.run .b.cancel -side right -padx {6 0}

grid .top -sticky w
grid .com -sticky ew -padx 6 -pady {2 4}
grid .nb -sticky nsew -padx 6
grid .b -sticky ew
grid rowconfigure . 2 -weight 1
grid columnconfigure . 0 -weight 1

update idletasks
set wmax 0; set hmax 0
foreach i $insts {
    set wmax [expr {max($wmax, [winfo reqwidth .nb.$i.c.f])}]
    set hmax [expr {max($hmax, [winfo reqheight .nb.$i.c.f])}]
}
set room [expr {[winfo screenheight .] - [winfo reqheight .top] - [winfo reqheight .com] - [winfo reqheight .b] - 160}]
foreach i $insts { .nb.$i.c configure -width $wmax -height [expr {min($hmax, max($room, 250))}] }

if {[info exists env(EPIC_FORM_AUTORUN)]} { after 300 run_clicked }
