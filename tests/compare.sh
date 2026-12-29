#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
export NODE_ENV=production
node tests/catalog.mjs --check
node tests/compare.mjs
