#!/usr/bin/env fish

set -l cpu (top -bn1 | awk '/^%Cpu/ { printf "%d", 100 - $8 }')
set -l ram (free | awk '/^Mem:/ { printf "%d", $3 / $2 * 100 }')
set -l gpu (nvtop -s 2>/dev/null | jq -r '.[0].gpu_util // empty | rtrimstr("%") | tonumber | round' 2>/dev/null | head -n 1)
test -z "$gpu"; and set gpu "?"
set -l disk (df -Ph / | awk 'NR==2 { print $4 }')
set -l diskpct (df -P / | awk 'NR==2 { gsub("%", "", $5); print $5 }')

set -l state "on"
if test (string match -r '^\d+$' -- "$diskpct") = "$diskpct"; and test "$diskpct" -ge 90
    set state "warn"
end

jq -cn \
    --arg cpu "$cpu" \
    --arg ram "$ram" \
    --arg gpu "$gpu" \
    --arg disk "$disk" \
    --arg state "$state" \
    '{
        icon: "speed",
        text: ("CPU " + $cpu + "% RAM " + $ram + "% GPU " + $gpu + "% DISK " + $disk),
        alt: ($cpu + "% " + $ram + "% " + $gpu + "% " + $disk),
        tooltip: ("CPU: " + $cpu + "%\nRAM: " + $ram + "%\nGPU: " + $gpu + "%\nDisk free: " + $disk),
        state: $state,
        data: {
            cpu: ($cpu | tonumber),
            ram: ($ram | tonumber),
            gpu: (if $gpu == "?" then null else ($gpu | tonumber) end),
            disk_free: $disk
        }
    }'
