#!/usr/bin/env bash
# Hora en el panel; fecha y hora completas en el globo de ayuda

readonly ICON="$(dirname "$(readlink -f "$0")")/../assets/icons/clock.svg"

echo "<img>${ICON}</img><txt>$(date '+%H:%M')</txt>"
printf '<tool>\uf073  %s</tool>\n' "$(date '+%d %B %A %H:%M')"
