#!/usr/bin/env bash
export LC_ALL=C

interval="${SYSMON_INTERVAL:-2}"
topn="${SYSMON_TOP:-6}"
nvsmi="${SYSMON_NVSMI:-1}"
diskpath="${SYSMON_DISK:-/}"
tempglob="${SYSMON_TEMP:-/sys/devices/platform/coretemp.0/hwmon/hwmon*/temp1_input}"

tmp=$(mktemp -d "${XDG_RUNTIME_DIR:-/tmp}/sysmon.XXXXXX") || exit 1
trap 'rm -rf "$tmp"' EXIT
trap 'exit 0' INT TERM HUP PIPE

ncpu=$(nproc 2>/dev/null || echo 1)
page=$(getconf PAGESIZE 2>/dev/null || echo 4096)

num() { [[ $1 =~ ^-?[0-9]+(\.[0-9]+)?$ ]] && printf '%s' "$1" || printf 'null'; }
str() { local s=${1//\\/\\\\}; s=${s//\"/\\\"}; printf '"%s"' "$s"; }
rd()  { local v; [ -r "$1" ] && read -r v < "$1" 2>/dev/null && printf '%s' "$v"; }
now_ms() { date +%s%3N; }

kernel=$(uname -r)
cpumodel=$(sed -n 's/^model name[[:space:]]*:[[:space:]]*//p' /proc/cpuinfo | head -1)
cpumodel=${cpumodel//(R)/}; cpumodel=${cpumodel//(TM)/}; cpumodel=${cpumodel//Intel /}

snap() {
  awk '
    FILENAME == "/proc/stat" {
      if ($1 !~ /^cpu/) nextfile
      t = 0; for (i = 2; i <= 9; i++) t += $i
      print "@" $1 "\t" t "\t" ($5 + $6)
      next
    }
    {
      line = $0; lp = index(line, "("); rp = 0
      while ((k = index(substr(line, rp + 1), ")")) > 0) rp += k
      comm = substr(line, lp + 1, rp - lp - 1)
      if (comm ~ /^(kworker|ksoftirqd|migration|irq|rcu[a-z_]*|cpuhp|idle_inject)\//) sub(/\/.*/, "", comm)
      n = split(substr(line, rp + 2), f, " ")
      if (n >= 22) print $1 "\t" (f[12] + f[13]) "\t" f[22] "\t" comm
      nextfile
    }' /proc/stat /proc/[0-9]*/stat 2>/dev/null
}

cpu_procs() {
  awk -F'\t' -v ncpu="$ncpu" -v topn="$topn" -v page="$page" '
    function esc(s) { gsub(/\\/, "\\\\", s); gsub(/"/, "\\\"", s); return s }
    NR == FNR { if (substr($1, 1, 1) == "@") { pt[$1] = $2; pi[$1] = $3 } else prev[$1] = $2; next }
    substr($1, 1, 1) == "@" {
      dt[$1] = $2 - pt[$1]; di[$1] = $3 - pi[$1]
      if ($1 != "@cpu") core[++nc] = $1
      next
    }
    {
      nm = $4; mem[nm] += $3 * page
      if (($1 in prev) && $2 > prev[$1]) cpu[nm] += $2 - prev[$1]
    }
    END {
      T = dt["@cpu"]
      tot = T > 0 ? 100 * (T - di["@cpu"]) / T : 0; if (tot < 0) tot = 0
      printf "\"cpu\":%.1f,\"cores\":[", tot
      for (k = 1; k <= nc; k++) {
        c = core[k]; v = dt[c] > 0 ? 100 * (dt[c] - di[c]) / dt[c] : 0; if (v < 0) v = 0
        printf "%s%.0f", (k > 1 ? "," : ""), v
      }
      n = 0; for (x in mem) names[++n] = x

      printf "],\"pc\":["
      for (k = 1; k <= topn && k <= n; k++) {
        best = 0
        for (i = 1; i <= n; i++) if (!u1[i] && (best == 0 || cpu[names[i]] > cpu[names[best]])) best = i
        u1[best] = 1; nm = names[best]
        printf "%s{\"n\":\"%s\",\"c\":%.1f,\"m\":%d}", (k > 1 ? "," : ""), esc(nm), (T > 0 ? 100 * cpu[nm] * ncpu / T : 0), mem[nm]
      }
      printf "],\"pm\":["
      for (k = 1; k <= topn && k <= n; k++) {
        best = 0
        for (i = 1; i <= n; i++) if (!u2[i] && (best == 0 || mem[names[i]] > mem[names[best]])) best = i
        u2[best] = 1; nm = names[best]
        printf "%s{\"n\":\"%s\",\"c\":%.1f,\"m\":%d}", (k > 1 ? "," : ""), esc(nm), (T > 0 ? 100 * cpu[nm] * ncpu / T : 0), mem[nm]
      }
      printf "]"
    }' "$1" "$2"
}

nvmetemp=""; fans=()
for h in /sys/class/hwmon/hwmon*; do
  case "$(rd "$h/name")" in
    nvme) [ -z "$nvmetemp" ] && [ -r "$h/temp1_input" ] && nvmetemp="$h/temp1_input" ;;
    asus) for f in "$h"/fan[0-9]_input; do [ -r "$f" ] && fans+=("$f"); done ;;
  esac
done
if [ ${#fans[@]} -eq 0 ]; then
  for f in /sys/class/hwmon/hwmon*/fan[0-9]_input; do [ -r "$f" ] && fans+=("$f"); done
fi

fans_json() {
  local out="" f lab
  for f in "${fans[@]}"; do
    lab=$(rd "${f%_input}_label"); lab=${lab%_fan}
    out+="${out:+,}{\"l\":$(str "$lab"),\"v\":$(num "$(rd "$f")")}"
  done
  printf '[%s]' "$out"
}

nvdev=""
for d in /sys/bus/pci/devices/*; do
  [ "$(rd "$d/vendor")" = "0x10de" ] || continue
  case "$(rd "$d/class")" in 0x03*) nvdev=$d; break ;; esac
done
nvname=""
if [ -n "$nvdev" ]; then
  info="/proc/driver/nvidia/gpus/${nvdev##*/}/information"
  [ -r "$info" ] && nvname=$(sed -n 's/^Model:[[:space:]]*//p' "$info" | head -1)
  [ -n "$nvname" ] || nvname="NVIDIA"
  nvname=${nvname#NVIDIA }; nvname=${nvname#GeForce }; nvname=${nvname% Laptop GPU}
fi
has_smi=0; [ "$nvsmi" = "1" ] && command -v nvidia-smi >/dev/null && has_smi=1

nv_holders() {
  find /proc/[0-9]*/fd -maxdepth 1 -lname '/dev/nvidia*' -printf '%h\n' 2>/dev/null \
    | cut -d/ -f3 | sort -u | while read -r p; do rd "/proc/$p/comm"; echo; done \
    | grep -v -e '^nvidia-smi$' -e '^$' | sort | uniq -c | sort -rn \
    | awk 'NR <= 4 { $1 = ""; sub(/^ /, ""); gsub(/"/, ""); printf "%s\"%s\"", (NR > 1 ? "," : ""), $0 }'
}

# nvidia-smi wakes the card up, so ask sysfs if it sleeps first
nvidia_json() {
  [ -n "$nvdev" ] || { printf 'null'; return; }
  local state util="" temp="" watts="" vu="" vt="" holders=""
  state=$(rd "$nvdev/power/runtime_status"); [ -n "$state" ] || state="active"
  if [ "$state" = "active" ]; then
    holders=$(nv_holders)
    if [ "$has_smi" = 1 ]; then
      IFS=',' read -r util temp watts vu vt < <(nvidia-smi -i 0 \
        --query-gpu=utilization.gpu,temperature.gpu,power.draw,memory.used,memory.total \
        --format=csv,noheader,nounits 2>/dev/null)
      util=${util// /}; temp=${temp// /}; watts=${watts// /}; vu=${vu// /}; vt=${vt// /}
    fi
  fi
  printf '{"name":%s,"state":%s,"util":%s,"temp":%s,"watts":%s,"vramU":%s,"vramT":%s,"holders":[%s]}' \
    "$(str "$nvname")" "$(str "$state")" "$(num "$util")" "$(num "$temp")" "$(num "$watts")" "$(num "$vu")" "$(num "$vt")" "$holders"
}

igcard=""
for c in /sys/class/drm/card[0-9] /sys/class/drm/card[0-9][0-9]; do
  [ -e "$c" ] || continue
  [ "$(rd "$c/device/vendor")" = "0x8086" ] && { igcard=$c; break; }
done
igfreq=""; igmax=""; igrc6=""
if [ -n "$igcard" ]; then
  for f in gt_act_freq_mhz gt/gt0/rps_act_freq_mhz gt_cur_freq_mhz; do [ -r "$igcard/$f" ] && { igfreq="$igcard/$f"; break; }; done
  for f in gt_max_freq_mhz gt/gt0/rps_max_freq_mhz; do [ -r "$igcard/$f" ] && { igmax="$igcard/$f"; break; }; done
  for f in power/rc6_residency_ms gt/gt0/rc6_residency_ms; do [ -r "$igcard/$f" ] && { igrc6="$igcard/$f"; break; }; done
fi

prev_rc6=""; prev_t=""; ig_out="null"
# writes to ig_out, a subshell would forget prev_rc6
intel_json() {
  [ -n "$igcard" ] || { ig_out="null"; return; }
  local fq mx rc t busy=""
  fq=$(rd "$igfreq"); mx=$(rd "$igmax")
  if [ -n "$igrc6" ]; then
    rc=$(rd "$igrc6"); t=$(now_ms)
    if [ -n "$prev_rc6" ] && [ -n "$rc" ] && [ "$t" -gt "$prev_t" ]; then
      busy=$(( 100 - (rc - prev_rc6) * 100 / (t - prev_t) ))
      (( busy < 0 )) && busy=0; (( busy > 100 )) && busy=100
    fi
    prev_rc6=$rc; prev_t=$t
  fi
  ig_out=$(printf '{"freq":%s,"max":%s,"busy":%s}' "$(num "$fq")" "$(num "$mx")" "$(num "$busy")")
}

bat=""; for b in /sys/class/power_supply/BAT*; do [ -d "$b" ] && { bat=$b; break; }; done

battery_json() {
  [ -n "$bat" ] || { printf 'null'; return; }
  local st full design nowv pw mins="" watts="" ac=0 p cyc
  st=$(rd "$bat/status"); cyc=$(rd "$bat/cycle_count")
  for p in /sys/class/power_supply/*; do
    [ "$(rd "$p/type")" = "Mains" ] && [ "$(rd "$p/online")" = "1" ] && ac=1
  done
  if [ -r "$bat/energy_full" ]; then
    full=$(rd "$bat/energy_full"); design=$(rd "$bat/energy_full_design"); nowv=$(rd "$bat/energy_now")
    pw=$(rd "$bat/power_now")
    [ -n "$pw" ] && [ "$pw" -gt 0 ] 2>/dev/null && watts=$(awk -v p="$pw" 'BEGIN{printf "%.1f", p/1e6}')
  else
    full=$(rd "$bat/charge_full"); design=$(rd "$bat/charge_full_design"); nowv=$(rd "$bat/charge_now")
    pw=$(rd "$bat/current_now")
    local volt; volt=$(rd "$bat/voltage_now")
    [ -n "$pw" ] && [ -n "$volt" ] && [ "$pw" -gt 0 ] 2>/dev/null && watts=$(awk -v i="$pw" -v u="$volt" 'BEGIN{printf "%.1f", i*u/1e12}')
  fi
  if [ -n "$pw" ] && [ "$pw" -gt 0 ] 2>/dev/null && [ -n "$nowv" ]; then
    case "$st" in
      Discharging) mins=$(( nowv * 60 / pw )) ;;
      Charging)    [ -n "$full" ] && mins=$(( (full - nowv) * 60 / pw )) ;;
    esac
  fi
  local health=""
  [ -n "$full" ] && [ -n "$design" ] && [ "$design" -gt 0 ] 2>/dev/null && health=$(( full * 100 / design ))
  [ "$cyc" = "0" ] && cyc=""
  printf '{"status":%s,"health":%s,"ac":%s,"watts":%s,"mins":%s,"cycles":%s}' \
    "$(str "$st")" "$(num "$health")" "$ac" "$(num "$watts")" "$(num "$mins")" "$(num "$cyc")"
}

diskdev=""
src=$(findmnt -no SOURCE "$diskpath" 2>/dev/null); src=${src%%\[*}
if [ -n "$src" ]; then
  pk=$(lsblk -no PKNAME "$src" 2>/dev/null | head -1)
  diskdev=${pk:-${src##*/}}
fi

prev_rx=""; prev_tx=""; prev_rd=""; prev_wr=""; prev_io_t=""; io_out='"rx":null,"tx":null,"rd":null,"wr":null'
io_json() {
  local rx tx rds="" wrs="" t dt nrx="null" ntx="null" nrd="null" nwr="null"
  read -r rx tx < <(awk -F'[: ]+' 'NR > 2 && $2 != "lo" { r += $3; s += $11 } END { print r + 0, s + 0 }' /proc/net/dev)
  [ -n "$diskdev" ] && [ -r "/sys/block/$diskdev/stat" ] && read -r _ _ rds _ _ _ wrs _ < "/sys/block/$diskdev/stat"
  t=$(now_ms)
  if [ -n "$prev_io_t" ] && [ "$t" -gt "$prev_io_t" ]; then
    dt=$(( t - prev_io_t ))
    nrx=$(( (rx - prev_rx) * 1000 / dt )); ntx=$(( (tx - prev_tx) * 1000 / dt ))
    if [ -n "$rds" ] && [ -n "$prev_rd" ]; then
      nrd=$(( (rds - prev_rd) * 512 * 1000 / dt )); nwr=$(( (wrs - prev_wr) * 512 * 1000 / dt ))
    fi
  fi
  prev_rx=$rx; prev_tx=$tx; prev_rd=$rds; prev_wr=$wrs; prev_io_t=$t
  io_out="\"rx\":$nrx,\"tx\":$ntx,\"rd\":$nrd,\"wr\":$nwr"
}

sample() {
  snap > "$tmp/b"
  local cp memT memA swT swF dfree tc tn
  cp=$(cpu_procs "$tmp/a" "$tmp/b")
  mv "$tmp/b" "$tmp/a"

  read -r memT memA swT swF < <(awk '/^MemTotal:/{t=$2} /^MemAvailable:/{a=$2} /^SwapTotal:/{st=$2} /^SwapFree:/{sf=$2}
                                     END{print t*1024, a*1024, st*1024, sf*1024}' /proc/meminfo)
  dfree=$(df -B1 --output=avail "$diskpath" 2>/dev/null | tail -1)
  tc=""
  for f in $tempglob; do [ -r "$f" ] && { tc=$(( $(rd "$f") / 1000 )); break; }; done
  tn=""; [ -n "$nvmetemp" ] && tn=$(( $(rd "$nvmetemp") / 1000 ))
  intel_json
  io_json

  printf '{%s,"memU":%s,"memT":%s,"swapU":%s,"swapT":%s,"diskFree":%s,"temp":%s,"nvmeTemp":%s,"fans":%s,%s,"bat":%s,"nv":%s,"ig":%s,"kernel":%s,"cpuModel":%s}\n' \
    "$cp" "$(num $(( memT - memA )))" "$(num "$memT")" "$(num $(( swT - swF )))" "$(num "$swT")" "$(num "$dfree")" \
    "$(num "$tc")" "$(num "$tn")" "$(fans_json)" "$io_out" "$(battery_json)" "$(nvidia_json)" "$ig_out" \
    "$(str "$kernel")" "$(str "$cpumodel")"
}

snap > "$tmp/a"
intel_json
io_json
sleep 0.5
while :; do
  sample || exit 0
  sleep "$interval"
done
