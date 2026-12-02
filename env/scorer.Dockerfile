FROM rocm/pytorch@sha256:4449f856653602317e4101a76fce599c7fcd58ccec2e539951fce5f73083179e

RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
        build-essential pkg-config curl ca-certificates libpng-dev ghostscript \
        texlive-latex-extra texlive-fonts-recommended texlive-lang-chinese texlive-xetex \
        nodejs fontconfig latexml && rm -rf /var/lib/apt/lists/*

RUN curl -fsSL https://codeload.github.com/ImageMagick/ImageMagick/tar.gz/refs/tags/7.1.1-47 | tar -xz -C /tmp \
    && cd /tmp/ImageMagick-7.1.1-47 \
    && ./configure --prefix=/opt/imagemagick --disable-docs --disable-openmp --without-perl \
       --without-x --without-magick-plus-plus --without-modules --with-quantum-depth=8 \
       --disable-hdri --with-png=yes --with-gslib=no \
    && make -j8 && make install
ENV PATH="/opt/imagemagick/bin:$PATH" \
    LD_LIBRARY_PATH="/opt/imagemagick/lib:$LD_LIBRARY_PATH" \
    MAGICK_CONFIGURE_PATH="/opt/imagemagick/etc/ImageMagick-7" \
    TEXMFSYSVAR="/var/lib/texmf"

RUN mkdir -p /usr/local/share/fonts \
    && curl -fsSL -o /usr/local/share/fonts/SourceHanSansSC-Regular.otf \
       https://raw.githubusercontent.com/adobe-fonts/source-han-sans/2.005R/OTF/SimplifiedChinese/SourceHanSansSC-Regular.otf \
    && fc-cache -f
COPY manifests/omni-requirements.txt manifests/mdp-requirements.txt /opt/bench-requirements/
ENV UV_PYTHON_INSTALL_DIR=/opt/cpython
RUN python -m pip install uv==0.13.12 \
    && uv python install 3.11.18 \
    && uv venv --seed --python 3.11.18 /opt/omni \
    && uv venv --seed --python 3.11.18 /opt/mdp \
    && /opt/omni/bin/python -m pip install --no-deps -r /opt/bench-requirements/omni-requirements.txt \
    && /opt/mdp/bin/python -m pip install --no-deps -r /opt/bench-requirements/mdp-requirements.txt mmeval==0.2.1
