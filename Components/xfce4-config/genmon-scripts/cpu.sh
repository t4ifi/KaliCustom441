#!/usr/bin/env bash

readonly ICON="$(dirname "$(readlink -f "$0")")/../assets/icons/cpu.svg"

# El uso se calcula con la diferencia desde la lectura anterior
state="${XDG_RUNTIME_DIR:-/tmp}/kc441-cpu-panel-$(id -u)"

get_cpu() {
    local user nice sys idle iowait irq softirq steal rest total pt=0 pi=0 dt di
    read -r _ user nice sys idle iowait irq softirq steal rest < /proc/stat
    total=$((user + nice + sys + idle + iowait + irq + softirq + steal))
    idle=$((idle + iowait))
    [[ -r "$state" ]] && read -r pt pi < "$state"
    echo "$total $idle" > "$state"
    dt=$((total - ${pt:-0})); di=$((idle - ${pi:-0}))
    # Dos lecturas en el mismo instante darían una división por cero
    (( dt > 0 )) && echo $(( (1000 * (dt - di) / dt + 5) / 10 )) || echo 0
}

CPU=$(get_cpu)

echo "<img>${ICON}</img><txt>${CPU}%</txt>"
echo "<tool>CPU Usage: ${CPU}%</tool>"
