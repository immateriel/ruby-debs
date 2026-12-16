# syntax=docker/dockerfile:1

FROM buildpack-deps:bookworm AS builder

ENV DEBIAN_FRONTEND=noninteractive

# 1. Install build tools and fpm dependencies
RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    build-essential \
    wget \
    zlib1g-dev \
    libffi-dev \
    libyaml-dev \
    libreadline-dev \
    libgdbm-dev \
    libncurses5-dev \
    openssl \
    ruby \
    ruby-dev \
    && gem install fpm --no-document \
    && mkdir -p /out /opt/ruby-2.4 /opt/ruby-2.7 \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /out

# 2. Build OpenSSL 1.1.1w (archived under /source/old/1.1.1/)
RUN wget -O openssl-1.1.1w.tar.gz https://openssl.org/source/openssl-1.1.1w.tar.gz \
    && echo "cf3098950cb4d853ad95c0841f1f9c6d3dc102dccfcacd521d93925208b76ac8  openssl-1.1.1w.tar.gz" | sha256sum -c - \
    && tar -xzf openssl-1.1.1w.tar.gz \
    && cd openssl-1.1.1w \
    && ./config --prefix=/opt/openssl-1.1 --openssldir=/etc/ssl no-shared no-tests \
    && make -j"$(nproc)" \
    && make install_sw

ENV RUBY_CFLAGS=-DUSE_FFI_CLOSURE_ALLOC \
    optflags="-Wno-error=implicit-function-declaration" \
    CFLAGS="-Wno-error=implicit-function-declaration -fcommon"

# -------------------------
FROM builder AS builder-2.4

# 3. Build Ruby 2.4 linked against the isolated OpenSSL 1.1.1w
RUN wget -O ruby-2.4.10.tar.gz https://cache.ruby-lang.org/pub/ruby/2.4/ruby-2.4.10.tar.gz \
    && echo "93d06711795bfb76dbe7e765e82cdff3ddf9d82eff2a1f24dead9bb506eaf2d0  ruby-2.4.10.tar.gz" | sha256sum -c - \
    && tar -xzf ruby-2.4.10.tar.gz \
    && cd ruby-2.4.10 \
    && ./configure --prefix=/opt/ruby-2.4 --with-openssl-dir=/opt/openssl-1.1 --disable-install-doc \
    && make -j"$(nproc)" \
    && make install

# 4. Copy Debian maintainer scripts
COPY --chmod=755 ./2.4/*.sh /tmp/scripts/
COPY ./2.4/gemrc /opt/ruby-2.4/etc/gemrc

# 5. Install last RubyGems and Bundler for 2.4
ENV SSL_CERT_FILE=/etc/ssl/certs/ca-certificates.crt
RUN /opt/ruby-2.4/bin/gem update -N --system 3.3.27 \
    && /opt/ruby-2.4/bin/gem install -N bundler -v 2.3.27

# 6. Build Ruby 2.4 .deb with postinst/prerm hooks
RUN fpm -s dir -t deb \
        -n ruby-2.4 \
        -v 2.4.10 \
        -a amd64 \
        --license mit \
        --description "Ruby 2.4.10 with bundled OpenSSL 1.1.1w managed via update-alternatives" \
        -d "zlib1g" -d "libffi8" -d "libyaml-0-2" -d "libreadline8" \
        --after-install /tmp/scripts/postinst.sh \
        --before-remove /tmp/scripts/prerm.sh \
        --conflicts ruby \
        --provides ruby \
        --replaces ruby \
        --url "https://github.com/immateriel/ruby-debs" \
        --maintainer "<technique at immateriel dot fr>" \
        -p /out/ruby-2.4_2.4.10_amd64.deb \
        /opt/ruby-2.4

# -------------------------
FROM builder AS builder-2.7

# 7. Build Ruby 2.7 linked against the isolated OpenSSL 1.1.1w built before
RUN wget -O ruby-2.7.8.tar.gz https://cache.ruby-lang.org/pub/ruby/2.7/ruby-2.7.8.tar.gz \
    && echo "c2dab63cbc8f2a05526108ad419efa63a67ed4074dbbcf9fc2b1ca664cb45ba0  ruby-2.7.8.tar.gz" | sha256sum -c - \
    && tar -xzf ruby-2.7.8.tar.gz \
    && cd ruby-2.7.8 \
    && ./configure --prefix=/opt/ruby-2.7 --with-openssl-dir=/opt/openssl-1.1 --disable-install-doc \
    && make -j"$(nproc)" \
    && make install

RUN /opt/ruby-2.7/bin/gem update -N --system 3.4.22 \
    && /opt/ruby-2.7/bin/gem install -N bundler -v 2.4.22

COPY --chmod=755 ./2.7/*.sh /tmp/scripts/
COPY ./2.7/gemrc /opt/ruby-2.7/etc/gemrc

RUN fpm -s dir -t deb \
        -n ruby-2.7 \
        -v 2.7.8 \
        -a amd64 \
        --license mit \
        --description "Ruby 2.7.8 with bundled OpenSSL 1.1.1w managed via update-alternatives" \
        -d "zlib1g" -d "libffi8" -d "libyaml-0-2" -d "libreadline8" \
        --after-install /tmp/scripts/postinst.sh \
        --before-remove /tmp/scripts/prerm.sh \
        --conflicts ruby \
        --provides ruby \
        --replaces ruby \
        --url "https://github.com/immateriel/ruby-debs" \
        --maintainer "<technique at immateriel dot fr>" \
        -p /out/ruby-2.7_2.7.8_amd64.deb \
        /opt/ruby-2.7

# -------------------------
FROM builder AS builder-3.2

COPY --from=rust:slim-bookworm /usr/local/rustup /usr/local/rustup
ENV PATH="/usr/local/rustup/toolchains/1.100.1-x86_64-unknown-linux-gnu/bin:$PATH"

# 8. Build Ruby 3.2 linked against the system OpenSSL
RUN apt -y install uuid-dev libssl-dev libreadline-dev libyaml-dev build-essential
RUN wget -O ruby-3.2.11.tar.xz https://cache.ruby-lang.org/pub/ruby/3.2/ruby-3.2.11.tar.xz \
    && echo "c13aec0c206725d5d356acbae6e5fd8bffd92dc325aec14fd5dd7795d4b763d2  ruby-3.2.11.tar.xz" | sha256sum -c - \
    && tar -xJf ruby-3.2.11.tar.xz \
    && cd ruby-3.2.11 \
    && ./configure --prefix=/opt/ruby-3.2 --disable-install-doc --enable-yjit \
    && make -j"$(nproc)" \
    && make install

RUN /opt/ruby-3.2/bin/gem update -N --system && \
    /opt/ruby-3.2/bin/gem install -N bundler

COPY --chmod=755 ./3.2/*.sh /tmp/scripts/
COPY ./3.2/gemrc /opt/ruby-3.2/etc/gemrc

RUN fpm -s dir -t deb \
        -n ruby-3.2 \
        -v 3.2.11 \
        -a amd64 \
        --license mit \
        --description "Ruby 3.2.11 managed via update-alternatives" \
        # libcrypt1, libgmp10, libc6, libedit2, libncurses6, libssl3, libtinfo6, libgdbm6
        -d "zlib1g" -d "libffi8" -d "libyaml-0-2" -d "libreadline8" \
        --after-install /tmp/scripts/postinst.sh \
        --before-remove /tmp/scripts/prerm.sh \
        --conflicts ruby \
        --provides ruby \
        --replaces ruby \
        --url "https://github.com/immateriel/ruby-debs" \
        --maintainer "<technique at immateriel dot fr>" \
        -p /out/ruby-3.2_3.2.11_amd64.deb \
        /opt/ruby-3.2

# -------------------------
# Final export stage, gives *.deb in current directory
# > docker build --output type=local,dest=. ./
FROM scratch AS artifact
COPY --from=builder-2.4 /out/ruby-*.deb /
COPY --from=builder-2.7 /out/ruby-*.deb /
COPY --from=builder-3.2 /out/ruby-*.deb /
