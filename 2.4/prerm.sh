#!/bin/sh
set -e

if [ "$1" = "remove" ] || [ "$1" = "deconfigure" ]; then
  update-alternatives --remove ruby /opt/ruby-2.4/bin/ruby
fi
