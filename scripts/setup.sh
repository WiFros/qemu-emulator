#!/bin/sh

set -eu
SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)

"${SCRIPT_DIR}/install-deps.sh" --local
"${SCRIPT_DIR}/fetch-assets.sh"
"${SCRIPT_DIR}/build-rootfs.sh"
"${SCRIPT_DIR}/create-data-disk.sh"

echo
echo "Setup complete. Run: ${SCRIPT_DIR}/run.sh"
