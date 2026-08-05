#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="${ROOT}/build"
SOLC_BIN="${SOLC:-solc}"

mkdir -p "${OUT}"

"${SOLC_BIN}" \
  --optimize \
  --bin \
  --abi \
  --overwrite \
  -o "${OUT}" \
  "${ROOT}/src/CounterRegistry.sol"

echo "artifacts written to ${OUT}"
