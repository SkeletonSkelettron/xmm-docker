#!/usr/bin/env bash
# XMM-Newton EPIC analysis tools for Ubuntu 24.04, without Docker: in WSL on Windows (windows open as normal
# Windows windows through WSLg) or on a Linux PC. Installs:
#   HEASoft 6.37.1 (compiled from source) in /opt/heasoft, SAS 22.1 (ESA's Ubuntu 24.04 build) in /opt/sas,
#   ds9, grace, xterm and the other tools from Ubuntu, the calibration files (CCF) in ~/ccf,
#   Claude Code with the xmm-sas-reduction, xmm-regions and xmm-epic-spectra skills, and the shell settings.
# Usage:  ./install.sh     (as your normal user; it asks for your password once, for apt and /opt)
# Run it again after an interruption or a "git pull": finished parts are skipped, the skills are refreshed.
# The first run takes about an hour, mostly the HEASoft compile; the SAS and CCF downloads run at the same time.
# Optional: CCF_DIR (default ~/ccf), DATA_DIR (default ~/xmm), XMM_SKIP_CCF=1 (keep the CCF as they are).
set -uo pipefail

HEASOFT_VERSION=6.37.1
HEASOFT_TGZ=heasoft-${HEASOFT_VERSION}src.tar.gz
HEASOFT_URL=https://heasarc.gsfc.nasa.gov/FTP/software/lheasoft/lheasoft${HEASOFT_VERSION}/${HEASOFT_TGZ}
# HEASoft parts that XMM work needs; the full source also has mission packages (Swift, NuSTAR, NICER, ...) that
# would double the build time
HEASOFT_KEEP="BUILD_DIR heacore tcltk attitude heatools heasptools heagen ftools image spectral Xspec licenses"
SAS_TGZ=sas_22.1.0-a8f2c2afa-20250304-ubuntu24.04-gcc13.3.0-x86_64.tgz
SAS_URL=https://xmm-tools.cosmos.esa.int/external/xmm_sas/sas/22.1.0/Linux/Ubuntu24.04/${SAS_TGZ}
HEADAS_DIR=/opt/heasoft
SAS_DIR=/opt/sas
CCF_DIR=${CCF_DIR:-$HOME/ccf}
DATA_DIR=${DATA_DIR:-$HOME/xmm}

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
work=$HOME/.cache/xmm-install
log=$work/logs
mkdir -p "$work/downloads" "$log"

say()  { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }
note() { printf '    %s\n' "$*"; }
warn() { printf '\033[1;33mwarning: %s\033[0m\n' "$*" >&2; }
die()  { printf '\n\033[1;31merror: %s\033[0m\n' "$*" >&2; exit 1; }

# get FILE URL: prints the path of FILE, taken from the project's downloads/ folder if it is there, otherwise
# downloaded into the cache with resume (the HEASARC and ESA servers sometimes drop long downloads)
get() {
    local f=$1 url=$2 out=$work/downloads/$1 i
    if [ -s "$here/downloads/$f" ]; then echo "$here/downloads/$f"; return 0; fi
    if [ -s "$out" ] && [ ! -e "$out.part" ]; then echo "$out"; return 0; fi
    echo "    downloading $f" >&2
    touch "$out.part"
    for i in $(seq 60); do
        if curl -fsSL --connect-timeout 30 --speed-limit 1000 --speed-time 60 -C - -o "$out" "$url"; then
            rm -f "$out.part"; echo "$out"; return 0
        fi
        echo "    retry $i ($(stat -c %s "$out" 2> /dev/null || echo 0) bytes so far)" >&2; sleep 10
    done
    echo "    could not download $url" >&2; return 1
}

#------- checks
[ "$(id -u)" != 0 ] || die "run it as your normal user, without sudo (it asks for the password when it needs it)"
. /etc/os-release
if [ "${ID:-}" != ubuntu ] || [ "${VERSION_ID:-}" != 24.04 ]; then
    die "this needs Ubuntu 24.04 (found: ${PRETTY_NAME:-unknown}), because SAS 22.1 is built for it.
       On Windows, install it in PowerShell with:  wsl --install -d Ubuntu-24.04"
fi
[ "$(uname -m)" = x86_64 ] || die "SAS is built for x86_64 only (found $(uname -m))"
avail=$(df -BG --output=avail "$HOME" | tail -1 | tr -dc 0-9)
[ "$avail" -ge 20 ] || warn "only ${avail} GB free; the install needs about 20 GB (HEASoft build, SAS, CCF)"
if grep -qi microsoft /proc/version 2> /dev/null && [ ! -d /mnt/wslg ]; then
    warn "WSLg was not found, so windows (ds9, forms, plots) will not show. In PowerShell: wsl --update"
fi
case $here in /mnt/*) warn "the project is on a Windows drive ($here); that works, but keep your data in Linux (~/xmm)";; esac

#------- 1. Ubuntu packages (HEASoft build as in HEASARC's Dockerfile, SAS, the workflow tools)
packages=(
    gcc g++ gfortran make libgsl-dev libfftw3-dev tcl8.6-dev tk8.6-dev liblapack-dev libblas-dev libcrypt-dev
    curl ca-certificates libcurl4-gnutls-dev libncurses-dev libreadline-dev
    libfile-which-perl libdevel-checklib-perl perl-modules python3-dev python3-pip python3-setuptools
    python-is-python3 tcsh lsb-release wget xorg-dev
    python3-astropy python3-numpy python3-scipy python3-matplotlib python3-requests python3-pyqt5
    libswitch-perl libcgi-pm-perl cpanminus
    saods9 xpa-tools grace wcstools lftp openssh-client rsync libglib2.0-bin
    bc file less git ripgrep procps psmisc zip unzip xterm x11-utils x11-xserver-utils fonts-dejavu-core feh
)
say "1/6 Ubuntu packages"
missing=$(dpkg-query -W -f='${Status} ${Package}\n' "${packages[@]}" 2>&1 | grep -vc '^install ok installed')
if [ "$missing" -gt 0 ] || ! perl -MShell -e 1 2> /dev/null; then
    note "installing ${#packages[@]} packages (sudo asks for your password)"
    sudo true || die "sudo is needed for apt and /opt"
    sudo apt-get update -q > "$log/apt.log" 2>&1 \
        && sudo env DEBIAN_FRONTEND=noninteractive apt-get install -y -q --no-install-recommends "${packages[@]}" \
            >> "$log/apt.log" 2>&1 \
        || { tail -20 "$log/apt.log"; die "apt failed; the full log is $log/apt.log"; }
    perl -MShell -e 1 2> /dev/null || sudo cpanm -n Shell >> "$log/apt.log" 2>&1 || die "cpanm Shell failed ($log/apt.log)"
else
    note "already installed"
fi
if ! python3 -c 'import beautifultable, astroquery, pypdf' 2> /dev/null; then
    note "python modules for SAS: beautifultable astroquery pypdf"
    pip install --user --break-system-packages -q beautifultable astroquery pypdf > "$log/pip.log" 2>&1 \
        || warn "pip failed ($log/pip.log); a few SAS python tasks may not work"
fi
for d in "$HEADAS_DIR" "$SAS_DIR"; do
    [ -w "$d" ] || { sudo true && sudo install -d -o "$(id -un)" -g "$(id -gn)" "$d"; } || die "cannot create $d"
done

#------- 2. calibration files and SAS, in the background while HEASoft compiles
say "2/6 calibration files and SAS (in the background)"
ccf_pid=
if [ "${XMM_SKIP_CCF:-0}" = 1 ]; then
    note "CCF: skipped (XMM_SKIP_CCF=1), using $CCF_DIR"
else
    note "CCF: downloading or updating into $CCF_DIR (~2.9 GB the first time), log $log/ccf.log"
    bash "$here/bin/update-ccf" "$CCF_DIR" > "$log/ccf.log" 2>&1 &
    ccf_pid=$!
fi

install_sas() {
    [ -f "$SAS_DIR/current/setsas.sh" ] && { echo "SAS is already installed"; return 0; }
    local tgz
    tgz=$(get "$SAS_TGZ" "$SAS_URL") || return 1
    cd "$SAS_DIR" && tar xzf "$tgz" || return 1
    SAS_PERL=/usr/bin/perl PERL=/usr/bin/perl ./install.sh < /dev/null || return 1
    ln -sfn "$(ls -d "$SAS_DIR"/xmmsas_*/ | head -n 1)" "$SAS_DIR/current"
    test -f "$SAS_DIR/current/setsas.sh"
}
if [ -f "$SAS_DIR/current/setsas.sh" ]; then
    note "SAS: already installed"; sas_pid=
else
    note "SAS: downloading (~1.5 GB) and installing into $SAS_DIR, log $log/sas.log"
    install_sas > "$log/sas.log" 2>&1 &
    sas_pid=$!
fi

#------- 3. HEASoft from source (configure options as in HEASARC's Dockerfile)
# The compile is serial on purpose: with "make -j", heacore builds the same third-party library from several
# targets at once and breaks.
say "3/6 HEASoft $HEASOFT_VERSION"
build_heasoft() {
    local tgz md5 b=$work/build
    tgz=$(get "$HEASOFT_TGZ" "$HEASOFT_URL") || return 1
    md5=$(get "$HEASOFT_TGZ.md5" "$HEASOFT_URL.md5") || return 1
    if [ "$(awk '{print $1}' "$md5")" != "$(md5sum < "$tgz" | awk '{print $1}')" ]; then
        echo "    $tgz is damaged (md5 differs); it was renamed to .bad, run install.sh again to download it anew"
        mv -f "$tgz" "$tgz.bad"; return 1
    fi
    rm -rf "$b" && mkdir -p "$b" && cd "$b" || return 1
    echo "    unpacking the source"
    tar xzf "$tgz" && cd "heasoft-$HEASOFT_VERSION" || return 1
    for d in */; do case " $HEASOFT_KEEP " in *" ${d%/} "*) ;; *) rm -rf "$d" ;; esac; done
    cd BUILD_DIR || return 1
    echo "    configure (log $log/heasoft-configure.log)"
    ./configure --prefix="$HEADAS_DIR" --with-tcl=/usr/lib/tcl8.6 --with-tk=/usr/lib/tk8.6 \
        --with-fftw=/usr --with-gsl=/usr > "$log/heasoft-configure.log" 2>&1 \
        || { tail -40 "$log/heasoft-configure.log"; return 1; }
    echo "    compiling: 20-60 minutes (log $log/heasoft-build.log)"
    make > "$log/heasoft-build.log" 2>&1 &
    local pid=$! t0=$SECONDS
    while kill -0 "$pid" 2> /dev/null; do
        sleep 60
        kill -0 "$pid" 2> /dev/null && echo "    ... $(( (SECONDS - t0) / 60 )) min"
    done
    wait "$pid" || { tail -60 "$log/heasoft-build.log"; return 1; }
    echo "    make install (log $log/heasoft-install.log)"
    make install > "$log/heasoft-install.log" 2>&1 || { tail -60 "$log/heasoft-install.log"; return 1; }
    cp -p ../Release_Notes* "$HEADAS_DIR/" 2> /dev/null || true
    mkdir -p "$HEADAS_DIR/caldb"
    cp -p ../heacore/perl/aht-caldb/caldb.config ../heacore/perl/aht-caldb/alias_config.fits "$HEADAS_DIR/caldb/" \
        || echo "    warning: caldb.config / alias_config.fits not found in the source"
    # HEADAS=/opt/heasoft, with the platform directory's contents linked one level up (as in HEASARC's Dockerfile)
    cd "$HEADAS_DIR" && for l in *64*/*; do ln -sfn "$l"; done
    cd "$work" && rm -rf "$b"
    test -f "$HEADAS_DIR/headas-init.sh" && test -x "$HEADAS_DIR/bin/xspec"
}
if [ -f "$HEADAS_DIR/headas-init.sh" ] && [ -x "$HEADAS_DIR/bin/xspec" ]; then
    note "already installed"
else
    build_heasoft || die "the HEASoft build failed; the logs are in $log. Run ./install.sh again after fixing the cause."
fi

#------- 4. Claude Code
say "4/6 Claude Code"
export PATH=$HOME/.local/bin:$PATH
if command -v claude > /dev/null; then
    note "already installed ($(claude --version 2> /dev/null | head -1))"
else
    curl -fsSL https://claude.ai/install.sh | bash > "$log/claude.log" 2>&1 \
        || warn "the Claude Code install failed ($log/claude.log); later: curl -fsSL https://claude.ai/install.sh | bash"
fi

#------- 5. skills, settings and the shell
say "5/6 skills and settings"
cfg=$HOME/.claude
mkdir -p "$cfg/skills" "$HOME/.local/bin" "$HOME/.config/xmm" "$DATA_DIR"
for s in "$here"/skills/*/; do
    n=$(basename "$s"); rm -rf "${cfg:?}/skills/$n"; cp -r "$s" "$cfg/skills/$n"
done
note "skills: $(cd "$here/skills" && echo */ | tr -d /)"
if [ ! -e "$cfg/CLAUDE.md" ]; then
    cp "$here/config/CLAUDE.md" "$cfg/CLAUDE.md"; note "Claude notes: $cfg/CLAUDE.md"
elif ! grep -q 'XMM-Newton analysis' "$cfg/CLAUDE.md"; then
    note "$cfg/CLAUDE.md exists and was left alone; $here/config/CLAUDE.md has the notes for this setup"
fi
install -m 755 "$here/bin/update-ccf" "$HOME/.local/bin/update-ccf"
install -m 644 "$here/config/Xresources" "$HOME/.config/xmm/Xresources"
block="# >>> xmm-newton (added by $here/install.sh; it replaces this block when run again) >>>
export HEADAS=$HEADAS_DIR
export XMM_SAS=$SAS_DIR/current
export SAS_CCFPATH=$CCF_DIR
export XMM_DATA=$DATA_DIR
export CALDB=https://heasarc.gsfc.nasa.gov/FTP/caldb
export CALDBCONFIG=$HEADAS_DIR/caldb/caldb.config
export CALDBALIAS=$HEADAS_DIR/caldb/alias_config.fits
export XENVIRONMENT=\$HOME/.config/xmm/Xresources
case \":\$PATH:\" in *\":\$HOME/.local/bin:\"*) ;; *) export PATH=\$HOME/.local/bin:\$PATH ;; esac
alias heainit='. \$HEADAS/headas-init.sh'
alias setsas='. \$XMM_SAS/setsas.sh'
# <<< xmm-newton <<<"
touch "$HOME/.bashrc"
sed -i '/^# >>> xmm-newton /,/^# <<< xmm-newton <<</d' "$HOME/.bashrc"
printf '\n%s\n' "$block" >> "$HOME/.bashrc"
note "shell settings: ~/.bashrc (heainit, setsas, SAS_CCFPATH=$CCF_DIR)"

#------- 6. wait for the background jobs and check
say "6/6 finishing"
failed=0
if [ -n "$sas_pid" ]; then
    note "waiting for SAS ..."
    wait "$sas_pid" || { tail -30 "$log/sas.log"; warn "the SAS install failed ($log/sas.log)"; failed=1; }
fi
if [ -n "$ccf_pid" ]; then
    note "waiting for the calibration files ..."
    wait "$ccf_pid" || warn "the CCF download stopped ($log/ccf.log); run update-ccf later, it continues"
fi
ncf=$(ls "$CCF_DIR"/*.CCF 2> /dev/null | wc -l)
check=$(
    export HEADAS=$HEADAS_DIR XMM_SAS=$SAS_DIR/current SAS_CCFPATH=$CCF_DIR
    . "$HEADAS/headas-init.sh" && echo "HEASoft: $(fversion 2>&1 | head -1)"
    . "$XMM_SAS/setsas.sh" > /dev/null 2>&1 && echo "SAS:     $(sasversion 2>&1 | grep -m1 -o 'xmmsas_[^ ]*')"
)
echo "$check" | sed 's/^/    /'
note "CCF:     $ncf files in $CCF_DIR"
note "ds9:     $(command -v ds9 || echo missing)   claude: $(command -v claude || echo missing)"
[ "$failed" = 0 ] && echo "$check" | grep -q xmmsas_ && echo "$check" | grep -q HEASoft || die "the install is not complete (see above); run ./install.sh again"

win=
grep -qi microsoft /proc/version 2> /dev/null && win="\\\\wsl.localhost\\${WSL_DISTRO_NAME:-Ubuntu-24.04}$(echo "$DATA_DIR" | tr / '\\')"
cat << EOF

Done. Open a new Ubuntu terminal (or run: source ~/.bashrc), then:
    cd $DATA_DIR        put the ODF .tar.gz archives here${win:+; in Windows Explorer: $win}
    claude              and ask, e.g. "unpack the archives and process them with SAS"
EOF
