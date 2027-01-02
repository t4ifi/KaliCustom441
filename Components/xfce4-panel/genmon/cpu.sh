#!/usr/bin/env bash

# Icono y dato van en un solo <txt> de dos líneas: genmon 4.3 pone <img> y <txt>
# uno al lado del otro en los paneles verticales, y el texto quedaba cortado.
readonly ICON=$'\xee\xa5\x90'   # «cpu» de la fuente feather

# El uso se calcula con la diferencia desde la lectura anterior
state="${XDG_RUNTIME_DIR:-/tmp}/nexora-cpu-panel-$(id -u)"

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

echo "<txt><span font_desc='feather 12'>${ICON}</span>
${CPU}%</txt>"
echo "<tool>CPU Usage: ${CPU}%</tool>"
