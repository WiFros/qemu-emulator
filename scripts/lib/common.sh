#!/bin/sh

set -eu

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
PROJECT_ROOT=$(CDPATH= cd -- "${SCRIPT_DIR}/.." && pwd)
TOOLS_ROOT="${PROJECT_ROOT}/.tools/root"

if [ -d "${TOOLS_ROOT}/usr/bin" ]; then
    PATH="${TOOLS_ROOT}/usr/bin:${PATH}"
    export PATH
fi

LOCAL_LIB_DIR="${TOOLS_ROOT}/usr/lib/x86_64-linux-gnu"
if [ -d "${LOCAL_LIB_DIR}" ]; then
    if [ -n "${LD_LIBRARY_PATH:-}" ]; then
        LD_LIBRARY_PATH="${LOCAL_LIB_DIR}:${LD_LIBRARY_PATH}"
    else
        LD_LIBRARY_PATH="${LOCAL_LIB_DIR}"
    fi
    export LD_LIBRARY_PATH
fi

export PROJECT_ROOT TOOLS_ROOT

die() {
    echo "error: $*" >&2
    exit 1
}

need_command() {
    command -v "$1" >/dev/null 2>&1 || die "required command not found: $1"
}
