#!/usr/bin/env bash
# Hora en el panel; fecha y hora completas en el globo de ayuda

# Icono y dato van en un solo <txt> de dos líneas: genmon 4.3 pone <img> y <txt>
# uno al lado del otro en los paneles verticales, y el texto quedaba cortado.
readonly ICON=$'\xee\xa4\xb9'   # «clock» de la fuente feather

echo "<txt><span font_desc='feather 12'>${ICON}</span>
$(date '+%H:%M')</txt>"
printf '<tool>\uf073  %s</tool>\n' "$(date '+%d %B %A %H:%M')"
