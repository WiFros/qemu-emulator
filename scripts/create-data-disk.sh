#!/bin/sh

set -eu
SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
. "${SCRIPT_DIR}/lib/common.sh"

need_command truncate
need_command mkfs.ext4

OUTPUT="${DATA_DISK_IMAGE:-${PROJECT_ROOT}/images/data.ext4}"
SIZE="${DATA_DISK_SIZE:-64M}"

mkdir -p "$(dirname -- "${OUTPUT}")"
truncate -s "${SIZE}" "${OUTPUT}"
mkfs.ext4 -F -q -L pocdata "${OUTPUT}"

echo "Created ${OUTPUT} (${SIZE}, raw ext4)"
