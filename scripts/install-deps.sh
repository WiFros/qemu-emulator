#!/bin/sh

set -eu
SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
. "${SCRIPT_DIR}/lib/common.sh"

usage() {
    cat <<EOF
Usage: $0 [--local|--system]

  --local   Download and extract Ubuntu packages under .tools (no sudo).
  --system  Install the recommended Ubuntu packages with sudo.
EOF
}

mode=${1:---local}

case "${mode}" in
    --system)
        exec sudo apt-get install -y \
            qemu-system-arm qemu-utils cpio e2fsprogs
        ;;
    --local)
        ;;
    -h|--help)
        usage
        exit 0
        ;;
    *)
        usage >&2
        exit 2
        ;;
esac

need_command apt-get
need_command dpkg-deb

PACKAGE_DIR="${PROJECT_ROOT}/.cache/packages/host"
mkdir -p "${PACKAGE_DIR}" "${TOOLS_ROOT}"

# qemu-system-arm supplies qemu-system-aarch64. The extra libraries are the
# direct dependencies absent from a minimal Ubuntu 24.04 WSL installation.
packages='qemu-system-arm qemu-system-common qemu-system-data qemu-utils cpio
libaio1t64 libbrlapi0.8 libcacard0 libdaxctl1 libfdt1 libibverbs1 libndctl6
libnl-3-200 libnl-route-3-200 libpmem1 librdmacm1t64 libslirp0 liburing2
libusb-1.0-0 libusbredirparser1t64'

echo "Downloading Ubuntu host packages..."
(
    cd "${PACKAGE_DIR}"
    # shellcheck disable=SC2086
    apt-get download ${packages}
)

echo "Extracting packages into ${TOOLS_ROOT}..."
for package_file in "${PACKAGE_DIR}"/*.deb; do
    dpkg-deb -x "${package_file}" "${TOOLS_ROOT}"
done

echo "Local tools are ready."
"${PROJECT_ROOT}/scripts/check-deps.sh"
