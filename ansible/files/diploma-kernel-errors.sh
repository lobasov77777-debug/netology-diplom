#!/bin/bash
set -euo pipefail
out=/var/lib/prometheus/node-exporter/diploma_kernel_errors.prom
tmp=$(mktemp "${out}.XXXXXX")
trap 'rm -f "$tmp"' EXIT
logs=$(journalctl -k -b --no-pager -o cat)
cpu=$(printf '%s\n' "$logs" | grep -Eic 'mce:.*(hardware error|machine check)|CPU[0-9]+.*(hardware error|machine check)' || true)
disk=$(printf '%s\n' "$logs" | grep -Eic 'I/O error|Buffer I/O error|blk_update_request.*error|EXT4-fs error|XFS.*error' || true)
{
  echo '# HELP node_diploma_cpu_kernel_errors CPU hardware error messages in current boot kernel journal'
  echo '# TYPE node_diploma_cpu_kernel_errors gauge'
  echo "node_diploma_cpu_kernel_errors $cpu"
  echo '# HELP node_diploma_disk_kernel_errors Disk and filesystem I/O error messages in current boot kernel journal'
  echo '# TYPE node_diploma_disk_kernel_errors gauge'
  echo "node_diploma_disk_kernel_errors $disk"
} > "$tmp"
chmod 0644 "$tmp"
mv -f "$tmp" "$out"
