#!/usr/bin/env bash

step="${SYSMON_HIST_STEP:-5}"
keep="${SYSMON_HIST_KEEP:-720}"
dir="${XDG_RUNTIME_DIR:-/tmp}"
out="$dir/sysmon-history.tsv"

exec 9>"$dir/sysmon-history.lock"
flock -n 9 || exit 0

exec 8<> <(:)
# sleep without starting sleep. cheap trick, zero processes
nap() { read -r -t "$1" -u 8 _ 2>/dev/null; }

tempf=""
for f in /sys/devices/platform/coretemp.0/hwmon/hwmon*/temp1_input; do [ -r "$f" ] && { tempf=$f; break; }; done
bat=""
for b in /sys/class/power_supply/BAT*; do [ -d "$b" ] && { bat=$b; break; }; done

rd() { local v; read -r v < "$1" 2>/dev/null && printf -v "$2" '%s' "$v"; }

cpu_now() {
  local _ u n s i w q sq st
  read -r _ u n s i w q sq st _ < /proc/stat
  ct=$(( u + n + s + i + w + q + sq + st )); ci=$(( i + w ))
}
net_now() {
  local line name rest a b
  nb=0
  { read -r; read -r
    while read -r line; do
      name=${line%%:*}; name=${name// /}
      [ "$name" = "lo" ] && continue
      rest=${line#*:}
      read -r a _ _ _ _ _ _ _ b _ <<< "$rest"
      nb=$(( nb + a + b ))
    done; } < /proc/net/dev
}
mem_pct() {
  local k v t=0 a=0
  while read -r k v _; do
    case "$k" in MemTotal:) t=$v ;; MemAvailable:) a=$v; break ;; esac
  done < /proc/meminfo
  mp=$(( t > 0 ? (t - a) * 100 / t : 0 ))
}

lines=()
if [ -r "$out" ]; then mapfile -t lines < "$out"; fi

cpu_now; pt=$ct; pi=$ci
net_now; pn=$nb; ptime=$EPOCHREALTIME

while :; do
  nap "$step"
  cpu_now; net_now; mem_pct
  dt=$(( ct - pt )); cp=$(( dt > 0 ? (dt - (ci - pi)) * 100 / dt : 0 ))
  now=$EPOCHREALTIME
  ms=$(( (${now//[.,]/} - ${ptime//[.,]/}) / 1000 )); (( ms < 1 )) && ms=1
  ns=$(( (nb - pn) * 1000 / ms ))
  pt=$ct; pi=$ci; pn=$nb; ptime=$now

  tc=0; [ -n "$tempf" ] && { rd "$tempf" tc; tc=$(( tc / 1000 )); }
  w=0
  if [ -n "$bat" ]; then
    st=""; rd "$bat/status" st
    if [ "$st" = "Discharging" ]; then
      pw=0; rd "$bat/power_now" pw
      w=$(( pw / 100000 )); w="$(( w / 10 )).$(( w % 10 ))"
    fi
  fi

  lines+=("${EPOCHSECONDS}	${cp}	${mp}	${tc}	${w}	${ns}")
  (( ${#lines[@]} > keep )) && lines=("${lines[@]: -keep}")
  printf '%s\n' "${lines[@]}" > "$out"
done
