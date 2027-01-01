#!/bin/bash
# Comprueba el sistema sin modificar nada. Equivale a: ./install.sh --check
exec bash "$(dirname -- "$(readlink -f -- "$0")")/install.sh" --check
