#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
for dir in react19.2 react19.3; do
  npm ci --prefix "$dir" --ignore-scripts --no-audit --no-fund
done
