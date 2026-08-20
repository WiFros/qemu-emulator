#!/bin/sh

set -eu
SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
. "${SCRIPT_DIR}/lib/common.sh"

TIMEOUT_SECONDS=${BOOT_TIMEOUT_SECONDS:-120}
LOG_FILE=${BOOT_LOG_FILE:-${PROJECT_ROOT}/images/boot.log}

need_command timeout
mkdir -p "$(dirname -- "${LOG_FILE}")"

echo "Booting QEMU for up to ${TIMEOUT_SECONDS}s..."
set +e
timeout --foreground "${TIMEOUT_SECONDS}" \
    "${PROJECT_ROOT}/scripts/run.sh" --self-test \
    > "${LOG_FILE}" 2>&1
status=$?
set -e

if [ "${status}" -eq 124 ]; then
    tail -n 80 "${LOG_FILE}" >&2
    die "QEMU boot timed out; full log: ${LOG_FILE}"
fi
if [ "${status}" -ne 0 ]; then
    tail -n 80 "${LOG_FILE}" >&2
    die "QEMU exited with status ${status}; full log: ${LOG_FILE}"
fi

required_markers='Linux version
[poc-init] init started
[poc-init] root filesystem is initramfs
[poc-test] shell command executed
[poc-test] uname: aarch64
[poc-test] procfs ready
[poc-test] sysfs ready'

echo "Validating boot milestones..."
printf '%s\n' "${required_markers}" | while IFS= read -r marker; do
    if grep -Fq "${marker}" "${LOG_FILE}"; then
        echo "  [ok] ${marker}"
    else
        echo "  [missing] ${marker}" >&2
        exit 1
    fi
done

if [ -r "${PROJECT_ROOT}/images/data.ext4" ]; then
    grep -Fq '[poc-test] virtio-block mounted' "${LOG_FILE}" \
        || die "virtio block verification failed"
    echo "  [ok] virtio block device mounted"
fi

grep -Fq '[poc-test] virtio-network present' "${LOG_FILE}" \
    || die "virtio network verification failed"
echo "  [ok] virtio network device detected"

grep -Fq '[poc-test] network IPv4 configured' "${LOG_FILE}" \
    || die "DHCP IPv4 configuration verification failed"
echo "  [ok] DHCP IPv4 address configured"

grep -Fq '[poc-test] network gateway reachable' "${LOG_FILE}" \
    || die "IP gateway reachability verification failed"
echo "  [ok] IP gateway reachable"

echo "Boot verification passed. Log: ${LOG_FILE}"
