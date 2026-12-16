#!/bin/bash
# Rebuild Tenacity 1.3.5 against wxWidgets 3.4.0 (fixes macOS 27 startup crash). Output: $W/final/Tenacity.app
set -euo pipefail
W=${TN_WORK:-/tmp/tn-build}; HERE=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$W"/{src,wx,deps}; cd "$W"
brew install cmake ninja portaudio portmidi libid3tag mad twolame vamp-plugin-sdk libebml libmatroska lilv libsndfile libsoxr lame flac libvorbis ffmpeg-full gettext
[ -d src/tenacity-1.3.5-src ] || { curl -sL -o src/t.tgz https://codeberg.org/tenacityteam/tenacity/releases/download/v1.3.5/tenacity-1.3.5-src.tar.gz; tar xzf src/t.tgz -C src; }
[ -d wx/wxWidgets-3.4.0 ] || { curl -sL https://github.com/wxWidgets/wxWidgets/releases/download/v3.4.0/wxWidgets-3.4.0.tar.bz2 | tar xj -C wx; }
cmake -G Ninja -S wx/wxWidgets-3.4.0 -B wx/build -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$W/wx-install" -DwxBUILD_SHARED=ON -DwxBUILD_TESTS=OFF -DwxBUILD_DEMOS=OFF -DwxBUILD_SAMPLES=OFF -DCMAKE_OSX_ARCHITECTURES=arm64
ninja -C wx/build install
cd deps
[ -d portsmf ] || git clone -q https://codeberg.org/tenacityteam/portsmf
[ -d soundtouch ] || git clone -q --depth 1 https://codeberg.org/soundtouch/soundtouch
[ -d libsbsms-2.3.0 ] || { curl -sL https://deb.debian.org/debian/pool/main/libs/libsbsms/libsbsms_2.3.0.orig.tar.gz | tar xz; }  # not the stargate fork: it lacks Slide::getInverseStretchedTime
for d in portsmf soundtouch libsbsms-2.3.0; do
  cmake -G Ninja -S $d -B b-$d -DCMAKE_BUILD_TYPE=Release -DBUILD_SHARED_LIBS=ON -DCMAKE_INSTALL_PREFIX="$W/deps-install" -DCMAKE_OSX_ARCHITECTURES=arm64 -DCMAKE_POLICY_VERSION_MINIMUM=3.5
  ninja -C b-$d install
done
cd "$W"
export PATH="$W/wx-install/bin:$PATH"
cmake -G Ninja -S src/tenacity-1.3.5-src -B tn-build -DCMAKE_BUILD_TYPE=Release -DVCPKG=OFF -DSBSMS=ON \
  -DwxWidgets_CONFIG_EXECUTABLE="$W/wx-install/bin/wx-config" -DCMAKE_PREFIX_PATH="$W/wx-install;$W/deps-install;/opt/homebrew" \
  -Dsbsms_LIBRARY="$W/deps-install/lib/libsbsms.dylib" -Dsbsms_INCLUDE_DIR="$W/deps-install/include" -DCMAKE_OSX_ARCHITECTURES=arm64
ninja -C tn-build
TN_WORK=$W python3 -I "$HERE/bundle.py" tn-build/bin/Release/Tenacity.app final/Tenacity.app
codesign --force --deep -s - final/Tenacity.app
echo "done: $W/final/Tenacity.app"
