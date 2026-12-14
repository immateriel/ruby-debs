#!/bin/sh
set -e

update-alternatives --install /usr/local/bin/ruby ruby /opt/ruby-3.2/bin/ruby 320 \
  --slave /usr/local/bin/gem gem /opt/ruby-3.2/bin/gem \
  --slave /usr/local/bin/bundle bundle /opt/ruby-3.2/bin/bundle \
  --slave /usr/local/bin/bundler bundler /opt/ruby-3.2/bin/bundler \
  --slave /usr/local/bin/irb irb /opt/ruby-3.2/bin/irb \
  --slave /usr/local/bin/rake rake /opt/ruby-3.2/bin/rake \
  --slave /usr/local/bin/rdoc rdoc /opt/ruby-3.2/bin/rdoc \
  --slave /usr/local/bin/ri ri /opt/ruby-3.2/bin/ri \
  --slave /usr/local/bin/erb erb /opt/ruby-3.2/bin/erb
