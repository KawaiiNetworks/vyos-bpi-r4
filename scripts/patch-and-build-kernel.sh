#!/bin/bash

set -e

# nowdir: $PROJECT_ROOT (vyos-bpi-r4)

# patches from huihuimoe/vyos-arm64-build
bash scripts/patch-vyos-build-from-huihuimoe.sh

# clone kernel
cd vyos-arm64-build/vyos-build/scripts/package-build/linux-kernel
git clone --branch 6.18-main --single-branch https://github.com/frank-w/BPI-Router-Linux linux
cd linux
git branch -m 6.18-vyos

# apply patches

# these 4 patches are from vyos/vyos-build and have been modified to fit the current kernel version
patch -p1 < $PROJECT_ROOT/patches/vyos-build/0001-linkstate-ip-device-attribute.patch
patch -p1 < $PROJECT_ROOT/patches/vyos-build/0002-inotify-support-for-stackable-filesystems.patch
patch -p1 < $PROJECT_ROOT/patches/vyos-build/0003-build-linux-perf-package.patch
# patch -p1 < $PROJECT_ROOT/vyos-arm64-build/vyos-build/scripts/package-build/linux-kernel/patches/kernel/v4-0001-nft_ct-Added-nfct_seqadj_ext_add-for-DNAT-ed-conn.patch # this patch is already included in 6.18-main

# these patches are from vyos/vyos-build
patch -p1 < $PROJECT_ROOT/patches/vyos-build/0004-l2tp-defer-route-at-tunnel-create.patch
patch -p1 < $PROJECT_ROOT/patches/vyos-build/0005-arm64-fix-relative-syscalltbl-path-in-Makefile.sysc.patch
patch -p1 < $PROJECT_ROOT/patches/vyos-build/0006-perf-jitdump-include-linux-string.h-for-strlcpy.patch

# these patches are authored by kawaii networks
patch -p1 < $PROJECT_ROOT/patches/BPI-Router-Linux/0001-bpi-r4-eth-name.patch
patch -p1 < $PROJECT_ROOT/patches/BPI-Router-Linux/0002-change-build-device-to-bpi-r4.patch
patch -p1 < $PROJECT_ROOT/patches/BPI-Router-Linux/0003-allow-run-as-root.patch
# add crypto support for mt7988a, which is used in BPI-R4 Pro. from frank-w/BPI-Router-Linux branch 6.18-crypto
patch -p1 < $PROJECT_ROOT/patches/BPI-Router-Linux/0004-bpi-r4-crypto.patch
mkdir -p utils/firmware/inside-secure/eip197_minifw/
curl -L -o utils/firmware/inside-secure/eip197_minifw/ifpp.bin "https://raw.githubusercontent.com/frank-w/BPI-Router-Linux/6.18-crypto/utils/firmware/inside-secure/eip197_minifw/ifpp.bin"
curl -L -o utils/firmware/inside-secure/eip197_minifw/ipue.bin "https://raw.githubusercontent.com/frank-w/BPI-Router-Linux/6.18-crypto/utils/firmware/inside-secure/eip197_minifw/ipue.bin"

cp $PROJECT_ROOT/patches/mt7988a_bpi-r4_defconfig arch/arm64/configs/mt7988a_bpi-r4_defconfig

bash build.sh importconfig
bash build.sh build
max_retries=5
count=0
until (
    rm -rf ../*.deb
    bash build.sh pack_debs
); do
    count=$((count + 1))
    echo "pack_debs attempt $count failed, retrying..."
    if [ $count -ge $max_retries ]; then
        echo "Failed after $max_retries attempts, exiting."
        exit 1
    fi
done
bash build.sh pack
ls -la ../*.deb
mv ../*.deb $PROJECT_ROOT/vyos-arm64-build/vyos-build/packages/
