#!/bin/sh
# Aggregate only. No arguments, file inventories, network access or state changes.
set -u
export LC_ALL=C
[ "$(/usr/bin/uname -s)" = Darwin ] || exit 2
printf 'macOS %s\n' "$(/usr/bin/sw_vers -productVersion | /usr/bin/cut -d. -f1)"
/usr/sbin/sysctl -n hw.memsize 2>/dev/null | /usr/bin/awk '/^[0-9]+$/ {printf "RAM_GiB=%.1f\n",$1/1073741824}'
/usr/sbin/sysctl -n hw.ncpu 2>/dev/null | /usr/bin/awk '/^[0-9]+$/ {printf "logical_cpus=%d\n",$1}'
volume=/System/Volumes/Data
[ -d "$volume" ] || volume=/
/bin/df -k "$volume" 2>/dev/null | /usr/bin/awk 'NR==2 && $2>0 && $4~/^[0-9]+$/ {printf "free_GiB=%.1f total_GiB=%.1f free_pct=%.1f\n",$4/1048576,$2/1048576,100*$4/$2}'

climate=$(/usr/bin/osascript -l JavaScript -e 'ObjC.import("Foundation"); var p=$.NSProcessInfo.processInfo; var s=["nominal","fair","serious","critical"]; var ts="unknown"; if (p.respondsToSelector("thermalState")) ts=s[Number(p.thermalState)] || "unknown"; var lp="unknown"; if (p.respondsToSelector("isLowPowerModeEnabled")) lp=p.isLowPowerModeEnabled ? "on" : "off"; "thermal_state=" + ts + "\nlow_power_mode=" + lp' 2>/dev/null)
case "$climate" in
  *thermal_state=*) printf '%s\n' "$climate" ;;
  *) printf 'thermal_state=unknown\nlow_power_mode=unknown\n' ;;
esac
power_source=$(/usr/bin/pmset -g batt 2>/dev/null | /usr/bin/awk '/AC Power/ {print "ac"; exit} /Battery Power/ {print "battery"; exit}')
case "$power_source" in
  ac|battery) ;;
  *) power_source=unknown ;;
esac
printf 'power_source=%s\n' "$power_source"

snapshot() {
  /usr/bin/vm_stat 2>/dev/null | /usr/bin/awk '
    /page size of/ {size=$8+0}
    /^Swapins:/ && $2 ~ /^[0-9]+[.]?$/ {i=$2+0; a=1}
    /^Swapouts:/ && $2 ~ /^[0-9]+[.]?$/ {o=$2+0; b=1}
    /^Compressions:/ && $2 ~ /^[0-9]+[.]?$/ {c=$2+0; d=1}
    END {if (a && b && d && size>0) printf "%.0f %.0f %.0f %.0f\n",size,i,o,c}'
}
prev=$(snapshot)
cpu_values=""
cpu_count=0
pressure_normal=0
pressure_elevated=0
pressure_critical=0
pressure_unknown=0
sample_seconds_total=0
for sample in 1 2 3; do
  printf 'sample=%d\n' "$sample"
  start=$(/bin/date +%s)
  # Ignore the first top report, which lacks a comparable CPU interval.
  top_out=$(
    {
      /usr/bin/top -l 2 -s 2 -stats pid,cpu,mem,cmprs,command 2>/dev/null
      printf '__NAMES__\n'
      /bin/ps -axo pid=,comm= 2>/dev/null
    } | /usr/bin/awk '
    function mib(s, u) {
      if (s !~ /^[0-9.]+[BKMG][+-]?$/) return -1
      u=s; gsub(/[0-9.+-]/,"",u)
      return (s+0)*1024^(index("BKMG",u)-3)
    }
    function clean(s) {
      gsub(/[\t\r\n"|]/," ",s); gsub(/  +/," ",s); sub(/^ +/,"",s); sub(/ +$/,"",s); return s
    }
    function group(n) {
      if(n ~ /^(Google Chrome|Safari|Firefox|firefox|Microsoft Edge|Brave Browser|Comet)/) return "browser"
      if(n ~ /^(mediaanalysisd|photoanalysisd)$/) return "media_analysis"
      if(n ~ /^(mds|mds_stores|mdworker|mdworker_shared|corespotlightd)$/) return "indexing"
      if(n ~ /^(bird|cloudd|fileproviderd|OneDrive|Dropbox|Google Drive)/) return "sync"
      if(n ~ /^(zoom.us|ZoomCefHelper|MSTeams|Microsoft Teams|Webex)/) return "meetings"
      if(n ~ /^(ChatGPT|Codex|TritonAI Harness|Claude)/) return "AI_apps"
      if(n=="WindowServer") return "display"
      if(n ~ /^(softwareupdated|installd|storedownloadd)$/) return "updates"
      return ""
    }
    /^__NAMES__$/ {in_ps=1; next}
    in_ps {
      if ($1 ~ /^[0-9]+$/) {
        pid=$1; $1=""; sub(/^ +/,"")
        n=split($0,a,"/"); fullname[pid]=clean(a[n])
      }
      next
    }
    /^Processes:/ {report++}
    report==2 && /CPU usage:/ {
      for (j=1;j<NF;j++) if ($j ~ /^[0-9.]+%$/ && $(j+1) ~ /^idle[,]?$/) {
        idle=substr($j,1,length($j)-1)+0
        if (idle>=0 && idle<=100) printf "cpu_busy_pct=%.1f\n",100-idle
        break
      }
    }
    report==2 && $1~/^[0-9]+[*-]?$/ && $2~/^[0-9.]+$/ {
      name=$5; for(j=6;j<=NF;j++) name=name " " $j
      name=clean(name)
      if (name=="top") next
      pid=$1; sub(/\*$/,"",pid); sub(/-$/,"",pid)
      m=mib($3); c=mib($4)
      pi_cpu[pid]=$2; pi_mem[pid]=m; pi_trunc[pid]=name; pids[++np]=pid
      k=group(name); if (!length(k)) next
      cpu[k]+=$2
      if (m<0 || c<0) bad[k]=1
      else {mem[k]+=m; compressed[k]+=c}
    }
    END {
      for (k in cpu) if(cpu[k]>=10 || mem[k]>=768) {
        printf "%s cpu_one_core_pct=%.1f",k,cpu[k]
        if(!bad[k]) printf " footprint_MiB=%.0f compressed_MiB=%.0f",mem[k],compressed[k]
        print ""
      }
      for (idx=1; idx<=np; idx++) {
        pid=pids[idx]
        name=fullname[pid]; if (!length(name)) name=pi_trunc[pid]
        name=clean(name)
        if (!length(name) || name=="top") continue
        if (!(name in nidx)) { nidx[name]=++nn; nname[nn]=name }
        i=nidx[name]; ncpu[i]+=pi_cpu[pid]
        if (pi_mem[pid]>=0) nmem[i]+=pi_mem[pid]; else nbad[i]=1
      }
      for (rank=1; rank<=5; rank++) {
        best=0; bestv=-1
        for (i=1;i<=nn;i++) if (!shown[i] && ncpu[i]>=10) {
          if (!best || ncpu[i]>bestv) { best=i; bestv=ncpu[i] }
        }
        if (!best) break
        shown[best]=1
        if (nbad[best]) printf "process name=\"%s\" cpu_one_core_pct=%.1f footprint_MiB=unknown\n",nname[best],ncpu[best]
        else printf "process name=\"%s\" cpu_one_core_pct=%.1f footprint_MiB=%.0f\n",nname[best],ncpu[best],nmem[best]
      }
      for (rank=1; rank<=5; rank++) {
        best=0; bestv=-1
        for (i=1;i<=nn;i++) if (!shown[i] && !nbad[i] && nmem[i]>=768) {
          if (!best || nmem[i]>bestv) { best=i; bestv=nmem[i] }
        }
        if (!best) break
        shown[best]=1
        printf "process name=\"%s\" cpu_one_core_pct=%.1f footprint_MiB=%.0f\n",nname[best],ncpu[best],nmem[best]
      }
    }'
  )
  [ -n "$top_out" ] && printf '%s\n' "$top_out"
  cpu=$(printf '%s\n' "$top_out" | /usr/bin/awk -F= '/^cpu_busy_pct=/ {print $2; exit}')
  case "$cpu" in
    ''|*[!0-9.]*) ;;
    *) cpu_values="${cpu_values}${cpu_values:+ }$cpu"; cpu_count=$((cpu_count + 1)) ;;
  esac
  pressure=$(/usr/sbin/sysctl -n kern.memorystatus_vm_pressure_level 2>/dev/null | /usr/bin/awk '
    $1==1 {print "normal"} $1==2 {print "elevated"} $1==4 {print "critical"}')
  case "$pressure" in
    normal) pressure_normal=$((pressure_normal + 1)) ;;
    elevated) pressure_elevated=$((pressure_elevated + 1)) ;;
    critical) pressure_critical=$((pressure_critical + 1)) ;;
    *) pressure=unknown; pressure_unknown=$((pressure_unknown + 1)) ;;
  esac
  printf 'pressure=%s\n' "$pressure"
  # Restricted hosts can deny top immediately. Preserve the sampling interval.
  elapsed=$(( $(/bin/date +%s) - start ))
  if [ "$elapsed" -lt 2 ]; then /bin/sleep 2; fi
  now=$(snapshot)
  interval=$(( $(/bin/date +%s) - start ))
  sample_seconds_total=$((sample_seconds_total + interval))
  printf 'interval_seconds=%d\n' "$interval"
  /usr/bin/awk -v a="$prev" -v b="$now" 'BEGIN{
    if(split(a,x)!=4 || split(b,y)!=4 || x[1]!=y[1]) exit
    for(j=2;j<=4;j++) if (y[j]<x[j]) exit
    s=x[1]/1048576
    printf "swap_in_MiB=%.1f swap_out_MiB=%.1f compressed_pages_MiB=%.1f\n",s*(y[2]-x[2]),s*(y[3]-x[3]),s*(y[4]-x[4])
  }'
  prev=$now
done
printf 'samples=3\n'
printf 'sample_seconds_total=%d\n' "$sample_seconds_total"
printf 'cpu_valid_samples=%d\n' "$cpu_count"
if [ -n "$cpu_values" ]; then
  printf '%s\n' $cpu_values | /usr/bin/awk '{v=$1+0; if(!n||v<lo) lo=v; if(!n||v>hi) hi=v; n++} END {if(n) printf "cpu_busy_min_pct=%.1f cpu_busy_max_pct=%.1f\n",lo,hi}'
fi
printf 'pressure_normal_samples=%d pressure_elevated_samples=%d pressure_critical_samples=%d pressure_unknown_samples=%d\n' "$pressure_normal" "$pressure_elevated" "$pressure_critical" "$pressure_unknown"
