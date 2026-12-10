#!/bin/sh
set -e

update-alternatives --install /usr/local/bin/ruby ruby /opt/ruby-2.7/bin/ruby 270 \
  --slave /usr/local/bin/gem gem /opt/ruby-2.7/bin/gem \
  --slave /usr/local/bin/bundle bundle /opt/ruby-2.7/bin/bundle \
  --slave /usr/local/bin/bundler bundler /opt/ruby-2.7/bin/bundler \
  --slave /usr/local/bin/irb irb /opt/ruby-2.7/bin/irb \
  --slave /usr/local/bin/rake rake /opt/ruby-2.7/bin/rake \
  --slave /usr/local/bin/rdoc rdoc /opt/ruby-2.7/bin/rdoc \
  --slave /usr/local/bin/ri ri /opt/ruby-2.7/bin/ri \
  --slave /usr/local/bin/erb erb /opt/ruby-2.7/bin/erb
