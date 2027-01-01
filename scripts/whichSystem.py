#!/usr/bin/python3
"""Estima el sistema operativo de un equipo por el TTL de su respuesta a ping."""

import re
import subprocess
import sys


def get_ttl(host):
    # Lista de argumentos, sin shell: el host nunca se interpreta como comando
    proc = subprocess.run(
        ["ping", "-c", "1", "-W", "3", "--", host],
        capture_output=True, text=True, check=False,
    )
    match = re.search(r"ttl=(\d+)", proc.stdout, re.IGNORECASE)
    return int(match.group(1)) if match else None


def get_os(ttl):
    if 0 <= ttl <= 64:
        return "Linux"
    if 65 <= ttl <= 128:
        return "Windows"
    return "Not Found"


if __name__ == "__main__":
    if len(sys.argv) != 2:
        print(f"\n[!] Uso: {sys.argv[0]} <direccion-ip>\n")
        sys.exit(1)
    target = sys.argv[1]
    value = get_ttl(target)
    if value is None:
        print(f"\n[!] {target} no responde a ping\n")
        sys.exit(1)
    print(f"\n\t{target} (ttl -> {value}): {get_os(value)}")
