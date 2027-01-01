#!/usr/bin/env bash

# Icono y dato van en un solo <txt> de dos líneas: genmon 4.3 pone <img> y <txt>
# uno al lado del otro en los paneles verticales, y el texto quedaba cortado.
readonly ICON=$'\xee\xa6\xb9'   # «pie-chart» de la fuente feather
MEM=$(awk '/^MemTotal/ {t=$2} /^MemAvailable/ {a=$2} END {printf "%.0f", t ? (t-a)*100/t : 0}' /proc/meminfo)

echo "<txt><span font_desc='feather 12'>${ICON}</span>
${MEM}%</txt>"
echo "<tool>MEM Usage: ${MEM}%</tool>"
