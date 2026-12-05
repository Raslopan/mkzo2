#!/bin/bash
set -euo pipefail

version=22.12.0
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y build-essential pkg-config ca-certificates curl patch bzip2 \
  libssl-dev libxml2-dev libncurses-dev libsqlite3-dev uuid-dev libjansson-dev \
  libsrtp2-dev python3-dev libedit-dev openssl tcpdump

build_dir=$(mktemp -d)
cd "$build_dir"
base=https://downloads.asterisk.org/pub/telephony/asterisk
curl -fsSLo "asterisk-${version}.tar.gz" "$base/asterisk-${version}.tar.gz"
curl -fsSLo asterisk.sha256 "$base/asterisk-${version}.sha256"
sha256sum --check asterisk.sha256
tar xzf "asterisk-${version}.tar.gz"
cd "asterisk-$version"
./configure --with-pjproject-bundled
make -j2
make install
test -f /usr/lib/asterisk/modules/res_srtp.so
make samples
