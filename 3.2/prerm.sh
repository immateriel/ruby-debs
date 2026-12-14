#!/bin/sh
set -e

if [ "$1" = "remove" ] || [ "$1" = "deconfigure" ]; then
  update-alternatives --remove ruby /opt/ruby-3.2/bin/ruby
fi
