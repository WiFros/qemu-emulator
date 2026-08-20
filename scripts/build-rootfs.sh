#!/bin/sh

set -eu
SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
. "${SCRIPT_DIR}/lib/common.sh"

need_command cpio
need_command gzip

BUSYBOX="${PROJECT_ROOT}/images/busybox-arm64"
STAGING="${PROJECT_ROOT}/rootfs/.staging"
OUTPUT="${PROJECT_ROOT}/images/initramfs.cpio.gz"

[ -x "${BUSYBOX}" ] || die "ARM64 BusyBox not found; run scripts/fetch-assets.sh first"

rm -rf "${STAGING}"
mkdir -p \
    "${STAGING}/bin" "${STAGING}/sbin" \
    "${STAGING}/usr/bin" "${STAGING}/usr/sbin" \
    "${STAGING}/etc/udhcpc" "${STAGING}/proc" "${STAGING}/sys" \
    "${STAGING}/dev" "${STAGING}/run" "${STAGING}/tmp" \
    "${STAGING}/mnt/data" "${STAGING}/root"

cp "${PROJECT_ROOT}/rootfs/init" "${STAGING}/init"
cp "${PROJECT_ROOT}/rootfs/etc/motd" "${STAGING}/etc/motd"
cp "${PROJECT_ROOT}/rootfs/etc/profile" "${STAGING}/etc/profile"
cp "${PROJECT_ROOT}/rootfs/etc/udhcpc/default.script" \
    "${STAGING}/etc/udhcpc/default.script"
cp "${BUSYBOX}" "${STAGING}/bin/busybox"
touch "${STAGING}/etc/resolv.conf"
printf 'root:x:0:0:root:/root:/bin/sh\n' > "${STAGING}/etc/passwd"
printf 'root:x:0:\n' > "${STAGING}/etc/group"

chmod 0755 \
    "${STAGING}/init" \
    "${STAGING}/bin/busybox" \
    "${STAGING}/etc/udhcpc/default.script"
chmod 1777 "${STAGING}/tmp"

bin_applets='cat chmod cp cttyhack date dd dmesg echo grep hostname ip kill
ln ls mkdir mount mountpoint mv ping ps pwd rm sed sh sleep sync touch true
umount uname'
sbin_applets='halt ifconfig init mdev poweroff reboot route switch_root udhcpc'

for applet in ${bin_applets}; do
    ln -s busybox "${STAGING}/bin/${applet}"
done
for applet in ${sbin_applets}; do
    ln -s ../bin/busybox "${STAGING}/sbin/${applet}"
done
ln -s ../../bin/busybox "${STAGING}/usr/bin/setsid"
ln -s ../../bin/busybox "${STAGING}/usr/bin/awk"
ln -s ../../bin/busybox "${STAGING}/usr/bin/head"

mkdir -p "${PROJECT_ROOT}/images"
(
    cd "${STAGING}"
    find . -print0 \
        | LC_ALL=C sort -z \
        | cpio --null -o --format=newc --owner=0:0 --reproducible 2>/dev/null \
        | gzip -9 -n > "${OUTPUT}.tmp"
)
mv "${OUTPUT}.tmp" "${OUTPUT}"

echo "Built ${OUTPUT} ($(du -h "${OUTPUT}" | awk '{print $1}'))"
