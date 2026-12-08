# XMM-Newton analysis desktop: HEASoft + SAS + ds9 + grace + Claude Code with the xmm-* skills, and a
# Linux desktop shown in the browser (noVNC). Made for Docker Desktop on Windows, works with any Docker/Podman.
#   build:  docker compose build            (HEASoft is compiled from source: 20-60 min, once)
#   run:    docker compose up -d, then open http://localhost:6080/vnc.html?autoconnect=1&resize=remote
# The calibration files (CCF) are not in the image: "update-ccf" downloads them into the xmm-ccf volume.
FROM ubuntu:24.04

ARG HEASOFT_VERSION=6.37.1
ARG HEASOFT_URL=https://heasarc.gsfc.nasa.gov/FTP/software/lheasoft/lheasoft${HEASOFT_VERSION}/heasoft-${HEASOFT_VERSION}src.tar.gz
# HEASoft components kept; the full source also has mission packages (Swift, NuSTAR, NICER, ...) that XMM work
# does not need and that would double the build time
ARG HEASOFT_KEEP="BUILD_DIR heacore tcltk attitude heatools heasptools heagen ftools image spectral Xspec licenses Docker"
ARG SAS_TGZ=sas_22.1.0-a8f2c2afa-20250304-ubuntu24.04-gcc13.3.0-x86_64.tgz
ARG SAS_URL=https://xmm-tools.cosmos.esa.int/external/xmm_sas/sas/22.1.0/Linux/Ubuntu24.04/${SAS_TGZ}

ENV DEBIAN_FRONTEND=noninteractive LANG=C.UTF-8 LC_ALL=C.UTF-8 TZ=UTC

#------- System packages: HEASoft build (as in HEASARC's Docker/Dockerfile), SAS, workflow tools, desktop
RUN apt-get update && apt-get -y install --no-install-recommends \
        gcc g++ gfortran make libgsl-dev libfftw3-dev tcl8.6-dev tk8.6-dev liblapack-dev libblas-dev libcrypt-dev \
        curl ca-certificates libcurl4-gnutls-dev libncurses-dev libreadline-dev \
        libfile-which-perl libdevel-checklib-perl perl-modules python3-dev python3-pip python3-setuptools \
        python-is-python3 tcsh lsb-release wget xorg-dev \
        python3-astropy python3-numpy python3-scipy python3-matplotlib python3-requests python3-pyqt5 \
        libswitch-perl libcgi-pm-perl cpanminus \
        saods9 xpa-tools grace wcstools lftp openssh-client rsync libglib2.0-bin \
        bc file less nano vim-tiny git ripgrep procps psmisc sudo zip unzip \
        tigervnc-standalone-server tigervnc-tools novnc python3-websockify fluxbox xterm autocutsel \
        x11-utils x11-xserver-utils fonts-dejavu-core feh \
 && rm -rf /var/lib/apt/lists/* \
 && cpanm -n Shell \
 && pip install --break-system-packages --no-cache-dir beautifultable astroquery pypdf

#------- HEASoft from source (configure options as in HEASARC's Dockerfile). Files already in the project's
# downloads/ folder are used instead of downloading (see README); downloads resume if the server drops them.
# TAR_OPTIONS: the archives carry uids that rootless Podman cannot map.
# The compile is serial on purpose: with "make -j", heacore builds the same third-party library from several
# targets at once and breaks (a serial build takes ~20 min on a fast PC, longer on a laptop). Only a failed
# configure, make or make install stops the build here; the small copies after it only warn, so they never cost
# a second compile.
COPY --chmod=755 rootfs/usr/local/bin/fetch-resume /usr/local/bin/
RUN --mount=type=bind,source=downloads,target=/tmp/downloads \
    export TAR_OPTIONS=--no-same-owner \
 && sed -i 's/\r$//' /usr/local/bin/fetch-resume \
 && mkdir -p /tmp/build && cd /tmp/build \
 && fetch-resume "$HEASOFT_URL" "heasoft-${HEASOFT_VERSION}src.tar.gz" /tmp/downloads \
 && fetch-resume "$HEASOFT_URL.md5" "heasoft-${HEASOFT_VERSION}src.tar.gz.md5" /tmp/downloads \
 && md5sum -c "heasoft-${HEASOFT_VERSION}src.tar.gz.md5" \
 && tar xzf "heasoft-${HEASOFT_VERSION}src.tar.gz" && rm "heasoft-${HEASOFT_VERSION}src.tar.gz" \
 && cd "heasoft-${HEASOFT_VERSION}" \
 && for d in */; do case " $HEASOFT_KEEP " in *" ${d%/} "*) ;; *) rm -rf "$d" ;; esac; done \
 && cd BUILD_DIR \
 && { ./configure --prefix=/opt/heasoft --with-tcl=/usr/lib/tcl8.6 --with-tk=/usr/lib/tk8.6 \
        --with-fftw=/usr --with-gsl=/usr > /tmp/build/configure.log 2>&1 || { tail -40 /tmp/build/configure.log; exit 1; }; } \
 && { make > /tmp/build/build.log 2>&1 || { tail -60 /tmp/build/build.log; exit 1; }; } \
 && { make install > /tmp/build/install.log 2>&1 || { tail -60 /tmp/build/install.log; exit 1; }; } \
 && { cp -p ../Release_Notes* /opt/heasoft/ || echo "warning: no Release_Notes"; } \
 && mkdir -p /opt/heasoft/caldb \
 && { cp -p ../heacore/perl/aht-caldb/caldb.config ../heacore/perl/aht-caldb/alias_config.fits /opt/heasoft/caldb/ \
        || echo "warning: caldb.config / alias_config.fits not found in the source"; } \
 && cd / && rm -rf /tmp/build
# HEADAS=/opt/heasoft, with the platform directory's contents linked one level up (as in HEASARC's Dockerfile)
RUN cd /opt/heasoft && for l in *64*/*; do ln -sf "$l"; done \
 && test -f /opt/heasoft/headas-init.sh && test -x /opt/heasoft/bin/xspec && test -x /opt/heasoft/bin/ftlist

#------- SAS (ESA's Ubuntu 24.04 build)
RUN --mount=type=bind,source=downloads,target=/tmp/downloads \
    export TAR_OPTIONS=--no-same-owner \
 && mkdir -p /opt/sas && cd /opt/sas \
 && fetch-resume "$SAS_URL" "$SAS_TGZ" /tmp/downloads && tar xzf "$SAS_TGZ" && rm "$SAS_TGZ" \
 && SAS_PERL=/usr/bin/perl PERL=/usr/bin/perl ./install.sh < /dev/null \
 && ln -s "$(ls -d /opt/sas/xmmsas_*/ | head -n 1)" /opt/sas/current \
 && test -f /opt/sas/current/setsas.sh

#------- User, Claude Code, skills and desktop files
RUN userdel -r ubuntu 2>/dev/null; useradd -m -s /bin/bash -u 1000 xmm \
 && mkdir -p /data /ccf /home/xmm/.claude && chown xmm:xmm /data /ccf /home/xmm/.claude
COPY rootfs/ /
COPY skills/ /opt/xmm/skills/
# strip Windows line endings, in case the project went through a Windows checkout or zip
RUN find /usr/local/bin /opt/xmm -type f \( -name '*.sh' -o -name '*.tcl' -o -name '*.md' -o -name '*.tsv' -o -perm -u+x \) \
        -exec sed -i 's/\r$//' {} + \
 && chmod +x /usr/local/bin/* && chown -R xmm:xmm /home/xmm

ENV HEADAS=/opt/heasoft \
    XMM_SAS=/opt/sas/current \
    SAS_CCFPATH=/ccf \
    CALDB=https://heasarc.gsfc.nasa.gov/FTP/caldb \
    CALDBCONFIG=/opt/heasoft/caldb/caldb.config \
    CALDBALIAS=/opt/heasoft/caldb/alias_config.fits \
    CLAUDE_CONFIG_DIR=/home/xmm/.claude \
    DISPLAY=:1 \
    SHELL=/bin/bash \
    PATH=/home/xmm/.local/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin

USER xmm
WORKDIR /home/xmm
RUN curl -fsSL https://claude.ai/install.sh | bash \
 && cat /opt/xmm/bashrc >> /home/xmm/.bashrc \
 && cp -r /opt/xmm/home/. /home/xmm/

WORKDIR /data
EXPOSE 6080
ENTRYPOINT ["/usr/local/bin/xmm-entrypoint"]
CMD ["desktop"]
