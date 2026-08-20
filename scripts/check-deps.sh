#!/bin/sh

set -eu
SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
. "${SCRIPT_DIR}/lib/common.sh"

failed=0

check() {
    label=$1
    command_name=$2
    if command -v "${command_name}" >/dev/null 2>&1; then
        printf '[ok]      %-24s %s\n' "${label}" "$(command -v "${command_name}")"
    else
        printf '[missing] %-24s %s\n' "${label}" "${command_name}"
        failed=1
    fi
}

echo "Host: $(uname -srm)"
if grep -qi microsoft /proc/version; then
    echo "WSL:  detected ($(uname -r))"
else
    echo "WSL:  not detected (the project also works on native Ubuntu)"
fi
echo

check "QEMU AArch64" qemu-system-aarch64
check "QEMU image tool" qemu-img
check "cpio" cpio
check "gzip" gzip
check "APT downloader" apt-get
check "Debian extractor" dpkg-deb
check "ext4 formatter" mkfs.ext4

if [ "${failed}" -ne 0 ]; then
    echo
    echo "Run: ${PROJECT_ROOT}/scripts/install-deps.sh --local"
    exit 1
fi

echo
qemu-system-aarch64 --version | sed -n '1p'
