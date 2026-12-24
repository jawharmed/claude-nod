#!/bin/bash
# Measures the memory and processor time of a running process while nothing happens.
#   scripts/measure.sh <process id> [seconds]
set -euo pipefail
process="$1" seconds="${2:-60}"

processor_time() { ps -o cputime= -p "$process" | awk -F: '{ print ($1 * 60 + $2) }'; }
before="$(processor_time)"
sleep "$seconds"
after="$(processor_time)"
memory="$(footprint -p "$process" | awk '/phys_footprint:/ { print $2, $3 }')"
resident="$(ps -o rss= -p "$process" | awk '{ printf "%.0f MB", $1 / 1024 }')"
awk -v a="$before" -v b="$after" -v s="$seconds" -v m="$memory" -v r="$resident" 'BEGIN {
  printf "Memory %s (resident size %s), processor %.2f s in %d s = %.2f %%\n", m, r, b - a, s, (b - a) / s * 100 }'
