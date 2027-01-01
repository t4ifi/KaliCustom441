#!/usr/bin/env bash

readonly ICON="$(dirname "$(readlink -f "$0")")/../assets/icons/pie-chart.svg"
MEM=$(awk '/^MemTotal/ {t=$2} /^MemAvailable/ {a=$2} END {printf "%.0f", t ? (t-a)*100/t : 0}' /proc/meminfo)

echo "<img>${ICON}</img><txt>${MEM}%</txt>"
echo "<tool>MEM Usage: ${MEM}%</tool>"
