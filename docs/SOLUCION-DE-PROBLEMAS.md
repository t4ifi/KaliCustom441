# Solución de problemas

Los logs están en `~/.local/state/nexorasys/logs/`.

## El escritorio no responde o se ve mal

1. Abre una consola con `Ctrl+Alt+F3` e inicia sesión con tu usuario.
2. Ejecuta `~/.local/bin/nexora-guardian seguro`. Vuelven el panel y el aspecto de Kali, sin Picom. Se deshace con `nexora-guardian normal`.
3. Si no basta, ve a la carpeta del proyecto y ejecuta `./install.sh --restore latest`.
4. Vuelve al escritorio con `Ctrl+Alt+F7` (o `F1`/`F2`, según el sistema).

## La terminal muestra «gitstatus failed to initialize»

Solo afecta al estado de Git en el prompt. Borra la copia descargada y abre otra terminal con internet; Powerlevel10k la descarga de nuevo:

```bash
rm -rf ~/.cache/gitstatus
```

## Kitty u otro programa no se instaló

El resumen final dice qué falló y el motivo aparece en rojo más arriba. Lo más habitual es que el sistema esté desactualizado o que APT estuviera ocupado:

```bash
sudo apt update && sudo apt full-upgrade
./install.sh --only kitty,terminals
```

Si kitty está instalado pero su ventana no se abre, ejecuta `kitty` desde otra terminal. Si menciona OpenGL, activa la aceleración 3D en los ajustes de la máquina virtual.

## Un componente falló

Sus cambios ya se deshicieron y los demás siguen instalados. Mira el log, corrige la causa y repite solo ese: `./install.sh --only nombre`.

| Síntoma | Qué hacer |
|---|---|
| «xfconf no responde» | Ejecuta el instalador desde una terminal dentro de XFCE |
| «APT quitaría…» | Actualiza Kali por completo (`sudo apt update && sudo apt full-upgrade`) y repite |
| `bad interpreter` o error de CRLF | Clona el repositorio con git dentro de Kali; no copies la carpeta desde Windows |
| Falla al compilar EWW | Lo demás funciona igual. Adjunta el log si abres un issue |
| Pantalla negra o parpadeos | `~/.local/bin/nexora-picom stop`. Si se arregla, `./install.sh --uninstall picom` |
| Picom no arranca | Revisa `/run/user/$(id -u)/nexora-picom.$(id -u).log` |
| El panel queda descolocado al cambiar la resolución | `./install.sh --only panel --force` |
| Falta un atajo | Ya estaba en uso. `./install.sh --only shortcuts --force-shortcuts` lo sustituye |
| La barra EWW no abre | Ejecuta `eww open sidebar` en una terminal para ver el error |
| Iconos raros en la terminal | `fc-list \| grep "Hack Nerd"`; si no sale nada, `./install.sh --only fonts --force` |

## Edité un archivo y el instalador no lo actualiza

Es intencionado: se respetan tus cambios. Con `--force` se reinstala, dejando backup.
