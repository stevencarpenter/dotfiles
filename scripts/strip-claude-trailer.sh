#!/usr/bin/env bash

set -euo pipefail

msg_file="$1"

sed -i.bak -E '/^Co-[Aa]uthored-[Bb]y: Claude/d' "$msg_file"
rm -f "${msg_file}.bak"
