#!/usr/bin/env bash
# Gets what building on Ubuntu 24.04 or later needs: packages, clang, wgpu-native, Blood 0.0.23 and the
# library repositories. They go in $BLOOD_PORT_ROOT (by default ~/blood-port).
#   linux/setup.sh && BLOOD_LIBS=~/blood-port/libs python3 build.py
set -euo pipefail
root=${BLOOD_PORT_ROOT:-$HOME/blood-port}
libs="agent backdrop backup clicks console credentials edit editor filedrop filesearch frameless frost highlight icons logtime mcp
  autosuggest childproc cmdblocks elevate ico mdblocks mediaplay sessions sessionwatch settings sftp snippets ssh termstream textcodec tiff tunnel update winpdf winshells"
get() { # URL SHA256 FILE
  curl -fsSL --retry 3 -o "$3" "$1"
  echo "$2  $3" | sha256sum -c -
}
mkdir -p "$root/libs"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

sudo apt-get update -qq
sudo apt-get install -yqq --no-install-recommends curl git unzip python3 clang-19 lld-19 \
  libwayland-dev libfreetype-dev libharfbuzz-dev libfontconfig-dev libxkbcommon-dev libxcb1-dev libxcb-randr0-dev libdbus-1-dev

if [ ! -e /usr/local/lib/libwgpu_native.so ]; then
  get https://github.com/gfx-rs/wgpu-native/releases/download/v29.0.1.1/wgpu-linux-x86_64-release.zip \
    95a4d90c071005a98d03eab348beaa6b07e16eb00d1dcdb9f8348f75eb97ec5a "$tmp/wgpu.zip"
  unzip -q "$tmp/wgpu.zip" -d "$tmp/wgpu"
  sudo mkdir -p /usr/local/include/webgpu
  sudo install -m 644 "$tmp"/wgpu/include/webgpu/*.h /usr/local/include/webgpu/
  sudo install -m 755 "$tmp/wgpu/lib/libwgpu_native.so" /usr/local/lib/
  sudo ldconfig
fi

if [ ! -x "$root/blood/blood" ]; then
  git clone -q --depth 1 --branch v0.0.23 https://github.com/anomalyco/blood "$root/blood"
  get https://github.com/anomalyco/blood/releases/download/v0.0.23/blood-0.0.23-linux-x86_64.tar.gz \
    22bc7b4896607dfc0d69dab91db54416b94367b81646e77d12054f682866ec9a "$tmp/blood.tar.gz"
  # The program and, beside it, its standard library.
  tar -xzf "$tmp/blood.tar.gz" -C "$root/blood" blood std-store
fi

for name in $libs; do
  [ -d "$root/libs/blood-$name" ] || git clone -q --depth 1 "https://github.com/msalexms/blood-$name" "$root/libs/blood-$name" &
done
wait
for name in $libs; do [ -e "$root/libs/blood-$name/package.blood" ] || { echo "blood-$name is missing"; exit 1; }; done
