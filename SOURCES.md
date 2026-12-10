## En vrac depuis un LLM

### Build the .deb package
    # DOCKER_BUILDKIT=1 docker build --output type=local,dest=. .
    docker build -f ./dockerfiles/Dockerfile-rubies --output type=local,dest=. ./dockerfiles/

### Install on Debian 12
    sudo apt install ./ruby-2.4.10_2.4.10_amd64.deb

### On peut aussi intégrer bundler !!!!

To include bundler (bundle and bundler binaries) as --slave alternatives, pre-install a Ruby 2.4-compatible version of Bundler (such as 2.3.26, the last 2.x series supporting Ruby 2.4, or 1.17.3) inside /opt/ruby-2.4.10 during the Docker build, and add both binaries to postinst.sh.

1. Update postinst.sh

Add --slave entries for both bundle and bundler:
bash
#!/bin/sh
set -e

update-alternatives --install /usr/local/bin/ruby ruby /opt/ruby-2.4.10/bin/ruby 240 \
  --slave /usr/local/bin/gem gem /opt/ruby-2.4.10/bin/gem \
  --slave /usr/local/bin/bundle bundle /opt/ruby-2.4.10/bin/bundle \
  --slave /usr/local/bin/bundler bundler /opt/ruby-2.4.10/bin/bundler \
  --slave /usr/local/bin/irb irb /opt/ruby-2.4.10/bin/irb \
  --slave /usr/local/bin/rake rake /opt/ruby-2.4.10/bin/rake \
  --slave /usr/local/bin/rdoc rdoc /opt/ruby-2.4.10/bin/rdoc \
  --slave /usr/local/bin/ri ri /opt/ruby-2.4.10/bin/ri \
  --slave /usr/local/bin/erb erb /opt/ruby-2.4.10/bin/erb
Use code with caution.
(Your existing prerm.sh needs no changes—removing the master ruby alternative automatically removes all attached slaves).

2. Update Dockerfile (Pre-install Bundler 2.3.26)

Add /opt/ruby-2.4.10/bin/gem install bundler -v 2.3.26 --no-document right after compiling Ruby so /opt/ruby-2.4.10/bin/bundle and /opt/ruby-2.4.10/bin/bundler exist before fpm packages the directory:
dockerfile
FROM debian:12-slim AS builder

ENV DEBIAN_FRONTEND=noninteractive

1. Install build tools and fpm dependencies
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
    ruby \
    ruby-dev \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /tmp/build

2. Build OpenSSL 1.1.1w (direct tarball mirror + GitHub fallback)
RUN (wget -O openssl-1.1.1w.tar.gz https://ibiblio.org \
     || wget -O openssl-1.1.1w.tar.gz https://github.com) \
    && echo "cf3098950cb4d853ad95c0841f1f9c6d3dc102dccfcacd521d93925208b76ac8  openssl-1.1.1w.tar.gz" | sha256sum -c - \
    && tar -xzf openssl-1.1.1w.tar.gz \
    && cd openssl-1.1.1w \
    && ./config --prefix=/opt/ruby-2.4.10/openssl --openssldir=/opt/ruby-2.4.10/openssl shared zlib \
    && make -j"$(nproc)" \
    && make install_sw

3. Build Ruby 2.4.10 and pre-install Bundler 2.3.26
RUN wget -O ruby-2.4.10.tar.gz https://ruby-lang.org \
    && echo "93d06711795bfb76dbe7e765e82cdff3ddf9d82eff2a1f24dead9bb506eaf2d0  ruby-2.4.10.tar.gz" | sha256sum -c - \
    && tar -xzf ruby-2.4.10.tar.gz \
    && cd ruby-2.4.10 \
    && ./configure \
        --prefix=/opt/ruby-2.4.10 \
        --with-openssl-dir=/opt/ruby-2.4.10/openssl \
        --disable-install-doc \
    && make -j"$(nproc)" \
    && make install \
    && /opt/ruby-2.4.10/bin/gem install bundler -v 2.3.26 --no-document

4. Copy Debian maintainer scripts
COPY postinst.sh prerm.sh /tmp/scripts/
RUN chmod +x /tmp/scripts/postinst.sh /tmp/scripts/prerm.sh

5. Install fpm and build the .deb with postinst/prerm hooks
RUN gem install fpm --no-document \
    && mkdir -p /out \
    && fpm -s dir -t deb \
        -n ruby-2.4.10 \
        -v 2.4.10 \
        -a amd64 \
        --description "Ruby 2.4.10 with bundled OpenSSL 1.1.1w and Bundler 2.3.26" \
        -d "zlib1g" -d "libffi8" -d "libyaml-0-2" -d "libreadline8" \
        --after-install /tmp/scripts/postinst.sh \
        --before-remove /tmp/scripts/prerm.sh \
        -p /out/ruby-2.4.10_2.4.10_amd64.deb \
        /opt/ruby-2.4.10

### Final export stage
FROM scratch AS artifact
COPY --from=builder /out/ruby-2.4.10_2.4.10_amd64.deb /
Use code with caution.

Verification After Install

Once installed via sudo apt install ./ruby-2.4.10_2.4.10_amd64.deb, check that bundle and bundler are properly linked as slaves:
bash
update-alternatives --display ruby
bundle -v  # Outputs: Bundler version 2.3.26
Use code with caution.
(Note: If you have an older Rails 4/5 app whose Gemfile.lock specifically demands Bundler 1.x, swap -v 2.3.26 for -v 1.17.3—or install both versions inside the image so bundle _1.17.3_ install works out of the box).
Would you like to pre-install both Bundler 1.17.3 and 2.3.26 in the package (so legacy Gemfile.lock files work automatically), or are you ready to build?


------------------


To bake /etc/gemrc (system-wide RubyGems defaults) and default Bundler build flags + local project path (vendor/bundle) directly into your .deb package, you can place a system-wide Bundler configuration at /etc/bundle/config (which Bundler automatically reads globally on Linux) alongside /etc/gemrc.
Below are the updated files to include both /etc/gemrc and /etc/bundle/config inside the .deb package.

1. How System-Wide Configs Work in Ruby & Bundler

• /etc/gemrc: Automatically loaded by gem for all users. Passing --with-openssl-dir=/opt/ruby-2.4.10/openssl and --use-system-libraries here ensures direct gem install commands link against your isolated OpenSSL 1.1.1w and Debian's system libxml2.
• /etc/bundle/config: Bundler reads /etc/bundle/config as its system-wide configuration layer (overridable per-user via ~/.bundle/config or per-app via .bundle/config). Setting BUNDLE_PATH: "vendor/bundle" here makes every bundle install isolate gems inside the project directory automatically without requiring sudo.

2. Updated Dockerfile (With /etc/gemrc & /etc/bundle/config)

(Note: Ensure the full tarball URLs for OpenSSL and Ruby are used in wget as shown below).
dockerfile
FROM debian:12-slim AS builder

ENV DEBIAN_FRONTEND=noninteractive

1. Install build tools and fpm dependencies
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
    ruby \
    ruby-dev \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /tmp/build

2. Build OpenSSL 1.1.1w (direct tarball mirror + GitHub fallback)
RUN (wget -O openssl-1.1.1w.tar.gz https://ibiblio.org \
     || wget -O openssl-1.1.1w.tar.gz https://github.com) \
    && echo "cf3098950cb4d853ad95c0841f1f9c6d3dc102dccfcacd521d93925208b76ac8  openssl-1.1.1w.tar.gz" | sha256sum -c - \
    && tar -xzf openssl-1.1.1w.tar.gz \
    && cd openssl-1.1.1w \
    && ./config --prefix=/opt/ruby-2.4.10/openssl --openssldir=/opt/ruby-2.4.10/openssl shared zlib \
    && make -j"$(nproc)" \
    && make install_sw

3. Build Ruby 2.4.10 and pre-install Bundler 1.17.3 + 2.3.26
RUN wget -O ruby-2.4.10.tar.gz https://ruby-lang.org \
    && echo "93d06711795bfb76dbe7e765e82cdff3ddf9d82eff2a1f24dead9bb506eaf2d0  ruby-2.4.10.tar.gz" | sha256sum -c - \
    && tar -xzf ruby-2.4.10.tar.gz \
    && cd ruby-2.4.10 \
    && ./configure \
        --prefix=/opt/ruby-2.4.10 \
        --with-openssl-dir=/opt/ruby-2.4.10/openssl \
        --disable-install-doc \
    && make -j"$(nproc)" \
    && make install \
    && /opt/ruby-2.4.10/bin/gem install bundler -v 1.17.3 -v 2.3.26 --no-document

4. Bake system-wide /etc/gemrc and /etc/bundle/config into the package
RUN mkdir -p /etc/bundle \
    && printf '%s\n' \
        '---' \
        'gem: --no-document --with-openssl-dir=/opt/ruby-2.4.10/openssl --use-system-libraries' \
        > /etc/gemrc \
    && printf '%s\n' \
        '---' \
        'BUNDLE_PATH: "vendor/bundle"' \
        'BUNDLE_BUILD__OPENSSL: "--with-openssl-dir=/opt/ruby-2.4.10/openssl"' \
        'BUNDLE_BUILD__PG: "--with-openssl-dir=/opt/ruby-2.4.10/openssl"' \
        'BUNDLE_BUILD__MYSQL2: "--with-openssl-dir=/opt/ruby-2.4.10/openssl"' \
        'BUNDLE_BUILD__PUMA: "--with-openssl-dir=/opt/ruby-2.4.10/openssl"' \
        'BUNDLE_BUILD__EVENTMACHINE: "--with-openssl-dir=/opt/ruby-2.4.10/openssl"' \
        'BUNDLE_BUILD__NOKOGIRI: "--use-system-libraries"' \
        > /etc/bundle/config

5. Copy Debian maintainer scripts
COPY postinst.sh prerm.sh /tmp/scripts/
RUN chmod +x /tmp/scripts/postinst.sh /tmp/scripts/prerm.sh

6. Build the .deb (marking /etc/gemrc and /etc/bundle/config as Debian config files)
RUN gem install fpm --no-document \
    && mkdir -p /out \
    && fpm -s dir -t deb \
        -n ruby-2.4.10 \
        -v 2.4.10 \
        -a amd64 \
        --description "Ruby 2.4.10 with OpenSSL 1.1.1w, Bundler, and preconfigured system build flags" \
        -d "zlib1g" -d "libffi8" -d "libyaml-0-2" -d "libreadline8" \
        --config-files /etc/gemrc \
        --config-files /etc/bundle/config \
        --after-install /tmp/scripts/postinst.sh \
        --before-remove /tmp/scripts/prerm.sh \
        -p /out/ruby-2.4.10_2.4.10_amd64.deb \
        /opt/ruby-2.4.10 \
        /etc/gemrc \
        /etc/bundle/config

### Final export stage
FROM scratch AS artifact
COPY --from=builder /out/ruby-2.4.10_2.4.10_amd64.deb /
Use code with caution.

3. Key Details in This Build

• --config-files in fpm: Marks /etc/gemrc and /etc/bundle/config as official Debian conffiles. If you customize them on a server later and upgrade the .deb, dpkg will preserve your changes instead of silently overwriting them.
• No sudo Needed for App Gems: Running bundle install as a regular deploy user inside /var/www/my-app automatically reads /etc/bundle/config, compiles C extensions against /opt/ruby-2.4.10/openssl, and installs everything into /var/www/my-app/vendor/bundle.
• Verify Active Bundler Settings After Install:bash
sudo apt install ./ruby-2.4.10_2.4.10_amd64.deb
bundle config list
Use code with caution.
Would you like to also include a profile script in /etc/profile.d/ruby-2.4.sh (to export GCC 12 compatibility CFLAGS automatically), or are you ready to build and test the .deb?

