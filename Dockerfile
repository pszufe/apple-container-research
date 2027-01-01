FROM ubuntu:26.04


ENV PLAYWRIGHT_BROWSERS_PATH=/opt/playwright-browsers

RUN apt update \
    && DEBIAN_FRONTEND=noninteractive apt install -y \
        apache2 \
        bubblewrap \
        build-essential \
        ca-certificates \
        curl \
        dnsutils \
        elan \
        git \
        htop \
        iproute2 \
        iputils-ping \
        jq \
        latexmk \
        less \
        latexdiff \
        links2 \
        locales \
        lsof \
        mc \
        nano \
        netcat-openbsd \
        nodejs \
        npm \
        openssh-server \
        osmium-tool \
        poppler-utils \
        procps \
        psmisc \
        python3 \
        python3-pip \
        python3-venv \
        ripgrep \
        strace \
        sysstat \
        tcpdump \
        texlive-latex-recommended \
        texlive-lang-cyrillic \
        texlive-latex-extra \
        texlive-fonts-recommended \
        texlive-fonts-extra \
        texlive-pictures \
        texlive-lang-polish \
        texlive-science \
        tmux \
        unzip \
        wget \
        vim \
        zstd \
        blender \
        inkscape \
        imagemagick \
        libgl1 \
        libegl1 \
        libgl1-mesa-dri \
        mesa-utils \
        xvfb \
        fonts-dejavu \
    && locale-gen en_US.UTF-8 \
    && rm -f /etc/ssh/ssh_host_* \
    && npm install -g @anthropic-ai/claude-code \
    && npm install -g @openai/codex \
    && npm install -g playwright@1.65.1 \
    && playwright install --with-deps chromium \
    && chmod -R a+rX "$PLAYWRIGHT_BROWSERS_PATH" \
    && apt clean \
    && rm -rf /var/lib/apt/lists/* \
    && mkdir -p /home/ubuntu/.codex \
    && chown -R ubuntu:ubuntu /home/ubuntu/.codex

ARG MINERU_REQUIREMENT="mineru>=4.0,<5"

RUN python3 -m venv /opt/mineru \
    && /opt/mineru/bin/python -m pip install --no-cache-dir "${MINERU_REQUIREMENT}" \
    && /opt/mineru/bin/mineru version --json

RUN ln -s /opt/mineru/bin/mineru /usr/local/bin/mineru


RUN /usr/bin/python3 -m venv /opt/research \
    && /opt/research/bin/python -m pip install --no-cache-dir --upgrade pip \
    && /opt/research/bin/python -m pip install --no-cache-dir \
        numpy scipy sympy matplotlib pandas pymupdf \
        OSMPythonTools osmnx pyrosm osmium quackosm \
        geojson geopandas shapely pyogrio pyproj \
    && /opt/research/bin/python -c "import numpy, scipy, sympy, matplotlib, pandas, pymupdf, OSMPythonTools, osmnx, pyrosm, osmium, quackosm, geojson, geopandas, shapely, pyogrio, pyproj"


ENV LANG=en_US.UTF-8
ENV LC_ALL=en_US.UTF-8

ENV JULIAUP_DEPOT_PATH=/home/ubuntu/.juliaup

RUN printf '%s\n' \
    "PLAYWRIGHT_BROWSERS_PATH=$PLAYWRIGHT_BROWSERS_PATH" \
    "JULIAUP_DEPOT_PATH=$JULIAUP_DEPOT_PATH" \
    "LANG=$LANG" \
    "LC_ALL=$LC_ALL" \
    >> /etc/environment

USER ubuntu
RUN curl -fsSL https://install.julialang.org | sh -s -- \
        --yes \
        --add-to-path=no \
        --default-channel="release" \
    && /home/ubuntu/.juliaup/bin/julia --version


RUN sed -i '1i case ":$PATH:" in *":$HOME/.juliaup/bin:"*) ;; *) export PATH="$HOME/.juliaup/bin:$PATH" ;; esac' /home/ubuntu/.bashrc

USER root

WORKDIR /work

RUN a2enmod include mime rewrite expires alias

COPY apache-ssi.conf /etc/apache2/conf-available/ssi.conf

RUN a2enconf ssi

RUN install -d -m 700 -o ubuntu -g ubuntu /home/ubuntu/.ssh

RUN mkdir -p /run/sshd /etc/ssh/sshd_config.d \
    && printf '%s\n' \
        'PermitRootLogin no' \
        'PasswordAuthentication no' \
        'KbdInteractiveAuthentication no' \
        'PubkeyAuthentication yes' \
        'AuthenticationMethods publickey' \
        'PermitEmptyPasswords no' \
        'AllowUsers ubuntu' \
        'AllowAgentForwarding no' \
        'X11Forwarding no' \
        'AllowTcpForwarding yes' \
        'PermitUserEnvironment ANTHROPIC_API_KEY,SEMANTICSCHOLAR_X_API_KEY,CODEX_HOME,JULIA_DEPOT_PATH' \
        > /etc/ssh/sshd_config.d/00-container.conf

EXPOSE 22 80


RUN /usr/bin/python3 -m venv /opt/architecture3d \
    && /opt/architecture3d/bin/pip install --no-cache-dir \
        numpy scipy shapely trimesh ezdxf svgpathtools \
        pymupdf pillow opencv-python-headless \
        scikit-image matplotlib networkx \
        mapbox-earcut pygltflib

RUN blender --background --python-expr \
    "import bpy; print(bpy.app.version_string)"

USER ubuntu

WORKDIR /work

