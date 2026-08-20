#!/bin/sh

set -eu
SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
. "${SCRIPT_DIR}/lib/common.sh"

need_command apt-get
need_command apt-cache
need_command dpkg-deb

APT_ROOT="${PROJECT_ROOT}/.cache/apt-arm64"
PACKAGE_DIR="${PROJECT_ROOT}/.cache/packages/arm64"
EXTRACT_DIR="${PROJECT_ROOT}/.cache/extracted/arm64"
SOURCE_LIST="${PROJECT_ROOT}/configs/apt/ubuntu-arm64.sources.list"

mkdir -p \
    "${APT_ROOT}/state/lists/partial" \
    "${APT_ROOT}/cache/archives/partial" \
    "${PACKAGE_DIR}" \
    "${EXTRACT_DIR}"
touch "${APT_ROOT}/status"

apt_options="-o Debug::NoLocking=1
-o APT::Architecture=arm64
-o APT::Architectures::=arm64
-o Dir::State=${APT_ROOT}/state
-o Dir::State::status=${APT_ROOT}/status
-o Dir::Cache=${APT_ROOT}/cache
-o Dir::Etc::sourcelist=${SOURCE_LIST}
-o Dir::Etc::sourceparts=-"

echo "Updating isolated Ubuntu arm64 package metadata..."
# shellcheck disable=SC2086
apt-get ${apt_options} update

# Resolve the current Noble virtual kernel package rather than hard-coding an ABI.
# shellcheck disable=SC2086
kernel_package=$(apt-cache ${apt_options} depends linux-image-virtual \
    | sed -n 's/^[[:space:]]*Depends: \(linux-image-[0-9][^ ]*\)$/\1/p' \
    | head -n 1)

[ -n "${kernel_package}" ] || die "could not resolve linux-image-virtual for arm64"
echo "Resolved ARM64 kernel package: ${kernel_package}"

rm -f "${PACKAGE_DIR}"/*.deb
(
    cd "${PACKAGE_DIR}"
    # shellcheck disable=SC2086
    apt-get ${apt_options} download "${kernel_package}" busybox-static
)

rm -rf "${EXTRACT_DIR}"
mkdir -p "${EXTRACT_DIR}/kernel" "${EXTRACT_DIR}/busybox"

kernel_deb=$(find "${PACKAGE_DIR}" -maxdepth 1 -type f -name "${kernel_package}_*.deb" | head -n 1)
busybox_deb=$(find "${PACKAGE_DIR}" -maxdepth 1 -type f -name 'busybox-static_*.deb' | head -n 1)
[ -n "${kernel_deb}" ] || die "downloaded kernel package not found"
[ -n "${busybox_deb}" ] || die "downloaded busybox-static package not found"

dpkg-deb -x "${kernel_deb}" "${EXTRACT_DIR}/kernel"
dpkg-deb -x "${busybox_deb}" "${EXTRACT_DIR}/busybox"

kernel_file=$(find "${EXTRACT_DIR}/kernel/boot" -maxdepth 1 -type f -name 'vmlinuz-*' | head -n 1)
config_file=$(find "${EXTRACT_DIR}/kernel/boot" -maxdepth 1 -type f -name 'config-*' | head -n 1)
busybox_file=$(find "${EXTRACT_DIR}/busybox" -type f -name busybox | head -n 1)

[ -n "${kernel_file}" ] || die "vmlinuz was not found in ${kernel_package}"
[ -n "${busybox_file}" ] || die "busybox binary was not found"

mkdir -p "${PROJECT_ROOT}/images"
cp "${kernel_file}" "${PROJECT_ROOT}/images/Image"
cp "${busybox_file}" "${PROJECT_ROOT}/images/busybox-arm64"
chmod 0755 "${PROJECT_ROOT}/images/busybox-arm64"
if [ -n "${config_file}" ]; then
    cp "${config_file}" "${PROJECT_ROOT}/images/kernel.config"
fi

dpkg-deb -f "${kernel_deb}" Package Version Architecture \
    > "${PROJECT_ROOT}/images/kernel.package"
dpkg-deb -f "${busybox_deb}" Package Version Architecture \
    > "${PROJECT_ROOT}/images/busybox.package"

echo "ARM64 kernel:  ${PROJECT_ROOT}/images/Image"
echo "ARM64 BusyBox: ${PROJECT_ROOT}/images/busybox-arm64"
