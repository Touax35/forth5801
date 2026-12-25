#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Lionel Tchernatinsky (lionel@tchernatins.ky)
# Concatenate the forthsh sources in load order into one file for the target.
# Usage: tools/bundle.sh [out-file]
# Default out-file: forthsh.fs (at repo root)

set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
root="$(dirname "$script_dir")"
out_arg="${1:-forthsh.fs}"
out="$out_arg"

if [[ "$out" != /* ]]; then
  out="$root/$out"
fi

order=(
  constants catch blocks line26 vp-core vp-show
  vp-edit vp-nav vp-keys shell capture
)

: >"$out"
for name in "${order[@]}"; do
  cat "$root/src/$name.fs" >>"$out"
done

lines="$(wc -l <"$out" | tr -d ' \t')"
echo "wrote $out_arg ($lines lines)"