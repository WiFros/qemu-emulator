#!/bin/sh

set -eu
SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
. "${SCRIPT_DIR}/lib/common.sh"
. "${PROJECT_ROOT}/configs/qemu.env"

network=1
disk=1
self_test=0
dry_run=0
gdb=0
hostfwd=${QEMU_HOSTFWD}

usage() {
    cat <<EOF
Usage: $0 [options]

Options:
  --no-network  Do not create the virtio-net-pci device.
  --no-disk     Do not attach the virtio-blk-pci data disk.
  --hostfwd RULE
                Forward a host port to the guest, for example
                tcp:127.0.0.1:9000-:9000.
  --self-test   Run guest boot checks and power off automatically.
  --dry-run     Print the resolved QEMU command without running it.
  --gdb         Start paused with a GDB server on TCP port 1234.
  -h, --help    Show this help.

At the shell use 'poweroff -f'. From the QEMU console use Ctrl-a x.
EOF
}

while [ "$#" -gt 0 ]; do
    case "$1" in
        --no-network) network=0 ;;
        --no-disk) disk=0 ;;
        --hostfwd)
            [ "$#" -ge 2 ] || die "--hostfwd requires a forwarding rule"
            hostfwd=$2
            shift
            ;;
        --self-test) self_test=1 ;;
        --dry-run) dry_run=1 ;;
        --gdb) gdb=1 ;;
        -h|--help) usage; exit 0 ;;
        *) usage >&2; die "unknown option: $1" ;;
    esac
    shift
done

need_command qemu-system-aarch64
[ -r "${KERNEL_IMAGE}" ] || die "kernel image not found: ${KERNEL_IMAGE}"
[ -r "${INITRAMFS_IMAGE}" ] || die "initramfs not found: ${INITRAMFS_IMAGE}"

append="${KERNEL_APPEND}"
if [ "${self_test}" -eq 1 ]; then
    append="${append} poc.autotest=1"
fi

set -- \
    qemu-system-aarch64 \
    -machine "${QEMU_MACHINE}" \
    -cpu "${QEMU_CPU}" \
    -smp "${QEMU_CPUS}" \
    -m "${QEMU_MEMORY}" \
    -nographic \
    -no-reboot \
    -kernel "${KERNEL_IMAGE}" \
    -initrd "${INITRAMFS_IMAGE}" \
    -append "${append}"

if [ -d "${TOOLS_ROOT}/usr/share/qemu" ]; then
    set -- "$@" -L "${TOOLS_ROOT}/usr/share/qemu"
fi

if [ "${disk}" -eq 1 ] && [ -r "${DATA_DISK_IMAGE}" ]; then
    set -- "$@" \
        -drive "if=none,file=${DATA_DISK_IMAGE},format=raw,id=hd0" \
        -device virtio-blk-pci,drive=hd0,romfile=
fi

if [ "${network}" -eq 1 ]; then
    netdev=${QEMU_NETDEV}
    if [ -n "${hostfwd}" ]; then
        netdev="${netdev},hostfwd=${hostfwd}"
    fi
    set -- "$@" \
        -netdev "${netdev}" \
        -device virtio-net-pci,netdev=net0,romfile=
else
    # Without an explicit network option QEMU creates a default NIC.
    set -- "$@" -nic none
fi

if [ "${gdb}" -eq 1 ]; then
    set -- "$@" -S -gdb tcp::1234
fi

if [ -n "${QEMU_EXTRA_ARGS}" ]; then
    # QEMU_EXTRA_ARGS is intentionally a shell word list controlled by the user.
    # shellcheck disable=SC2086
    set -- "$@" ${QEMU_EXTRA_ARGS}
fi

if [ "${dry_run}" -eq 1 ]; then
    printf '%s' "$(printf '%s' "$1")"
    shift
    for argument in "$@"; do
        printf ' %s' "$(printf '%s' "${argument}" | sed "s/'/'\\\\''/g; s/.*/'&'/")"
    done
    printf '\n'
    exit 0
fi

echo "Starting ARM64 QEMU virt machine. Exit with 'poweroff -f' or Ctrl-a x." >&2
exec "$@"
