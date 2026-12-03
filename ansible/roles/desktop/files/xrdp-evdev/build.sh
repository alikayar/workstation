#!/bin/sh
set -eu

export DEBIAN_FRONTEND=noninteractive
prefix=$1
apt-get -qq update
apt-get -y -qq --no-install-recommends install \
  build-essential ca-certificates git autoconf automake libtool pkg-config nasm \
  libssl-dev libpam0g-dev libx11-dev libxfixes-dev libxrandr-dev libxkbfile-dev \
  libfreetype-dev libpixman-1-dev xserver-xorg-dev

checkout() {
  git init -q "/src/$1"
  git -C "/src/$1" remote add origin "https://github.com/neutrinolabs/$1.git"
  git -C "/src/$1" fetch -q --depth=1 origin "$2"
  git -C "/src/$1" checkout -q --detach FETCH_HEAD
  git -C "/src/$1" submodule update --init --recursive --depth=1 -q
}

mkdir /src
checkout xrdp "$2"
checkout xorgxrdp "$3"
cd /src/xrdp
./bootstrap
./configure --prefix="$prefix" --sysconfdir="$prefix/etc" --localstatedir="$prefix/var" \
  --enable-strict-locations --runstatedir=/run/workstation-xrdp-evdev/service \
  --with-socketdir=/run/workstation-xrdp-evdev/sockets --with-systemdsystemunitdir=no \
  --with-pamconfdir="$prefix/pam.d" --enable-pam
make -j2
make install

cd /src/xorgxrdp
./bootstrap
PKG_CONFIG_PATH="$prefix/lib/pkgconfig" ./configure --prefix="$prefix" --sysconfdir="$prefix/etc" \
  --enable-strict-locations --disable-glamor
make -j2
make install

test -x "$prefix/sbin/xrdp"
test -x "$prefix/sbin/xrdp-sesman"
test -f "$prefix/etc/xrdp/km-0000041f.toml"
test -f "$prefix/lib/xorg/modules/input/xrdpkeyb_drv.so"
tar -C "$prefix" -czf /out/release.tar.gz .
