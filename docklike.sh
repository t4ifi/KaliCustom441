#!/bin/bash
# Docklike ya no se compila a mano: está empaquetado en Kali y forma parte del
# componente «panel». Este script se conserva por compatibilidad.
exec bash "$(dirname -- "$(readlink -f -- "$0")")/install.sh" --only panel "$@"
