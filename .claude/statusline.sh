#!/bin/sh
input=$(cat)
now=$(date +%s)

# Format seconds until reset as 3d4h / 2h13m / 45m
left() {
  s=$(( $1 - now )); [ "$s" -lt 0 ] && s=0
  d=$(( s / 86400 )); h=$(( s % 86400 / 3600 )); m=$(( s % 3600 / 60 ))
  if [ "$d" -gt 0 ]; then echo "${d}d${h}h"
  elif [ "$h" -gt 0 ]; then echo "${h}h${m}m"
  else echo "${m}m"; fi
}

out=""
for w in five_hour:5h seven_day:7d; do
  key=${w%%:*}; label=${w##*:}
  pct=$(printf '%s' "$input" | jq -r ".rate_limits.$key.used_percentage // empty")
  reset=$(printf '%s' "$input" | jq -r ".rate_limits.$key.resets_at // empty")
  [ -z "$pct" ] && continue
  seg="$label: $(printf '%.0f' "$pct")%"
  [ -n "$reset" ] && seg="$seg (reset $(left "${reset%.*}"))"
  out="${out:+$out · }$seg"
done
printf '%s\n' "${out:-usage: n/a}"
