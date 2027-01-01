# Diagnóstico del instalador 2.0

Auditoría de la versión 2: `install.sh`, `docklike.sh`, `pre-check.sh` y todas las configuraciones. Algunos archivos citados ya no existen.

Los problemas se han identificado leyendo el código y consultando las fuentes actuales de Kali, XFCE y EWW. No se ha reproducido la instalación antigua en una máquina.

## Qué rompía el escritorio

| # | Problema | Consecuencia | Solución |
|---|---|---|---|
| 1 | Movía `~/.config/xfce4` a `xfce4-00` y copiaba el de otra persona | Se perdía toda la configuración de XFCE | Se cambian solo las propiedades necesarias con xfconf |
| 2 | Segunda ejecución: `mv xfce4 xfce4-00` mete la carpeta dentro de la anterior | El original queda mezclado con la copia rota | Backups por ejecución que nunca se sobrescriben |
| 3 | Los monitores genmon se configuraban con `genmon-15.rc`. genmon 4.3.0 (Kali actual) lee xfconf | Monitores del panel vacíos | Ajustes escritos en xfconf |
| 4 | Whisker Menu actual guarda también en xfconf | Icono y opciones sin garantía de aplicarse | Ajustes escritos en xfconf |
| 5 | Rutas `/home/kali/...` en panel, menú, fondos, capturas y neofetch | Nada de eso funciona con otro usuario | Rutas calculadas al instalar |
| 6 | Posición del panel fija para 1920x1080 y perfiles de monitores ajenos (`LVDS-1`, `HDMI-1`, `VGA-1-2`) | Panel descolocado | Se usa el monitor principal real; `displays.xml` no se instala |
| 7 | `xfwm4.xml` apagaba el compositor de XFCE y Picom no se añadía al inicio | Escritorio sin compositor | `kc441-picom` arranca al entrar y, si falla, reactiva el de XFCE |
| 8 | `pkill xfconfd` mientras se copiaban sus archivos | xfconfd puede sobrescribir lo copiado | No se copian XML ni se mata xfconfd |
| 9 | `Mayúscula+S` y `Mayúscula+L` como atajos globales | No se puede escribir «S»; escribir «L» bloquea la pantalla | `Super+S` y `Super+L` |
| 10 | `.profile` ejecutaba `. ~/.cargo/env` sin comprobar si existe | En `sh`, un archivo ausente aborta el script: puede impedir iniciar sesión | `.profile` no se toca, y se repara el antiguo |

## Instalación incompleta

- **`wmname` no existe como paquete** en Debian ni en Kali (el programa viene en `suckless-tools`). APT cancela la orden entera, así que kitty, rofi, feh, bat y otros no se instalaban.
- **El plan B nunca se ejecutaba.** `run_cmd` devuelve 0 al elegir «continuar», por lo que el `|| { instalar uno por uno }` era inalcanzable.
- **Dependencias retiradas de Debian:** `libpcre3-dev` y `qt5-style-kvantum-themes`.
- **EWW** se compilaba sin `libgtk-3-dev` ni `libdbusmenu-gtk3-dev`.
- **Cursores:** `Radioactive-nord` es un submódulo sin `.gitmodules`; la carpeta llega vacía.
- **Éxito falso:** a partir de Powerlevel10k no se comprobaba ningún error, y el final siempre decía «COMPLETADA CON ÉXITO».

## Duplicados

- Docklike se compilaba dos veces, y la segunda se lanzaba con el panel abierto. Además está empaquetado en Kali.
- Kitty se instalaba por APT y en `/opt/kitty`; esa copia incluye OpenSSL 1.1, sin soporte.
- Fondos en tres sitios y pasos impresos dos veces.
- `lsd.deb` es la 0.22 y Kali tiene la 1.2: `dpkg -i` la degradaría.
- `.zshrc` recibía la línea de Powerlevel10k justo antes de ser borrado.

## Permisos y seguridad

- `sudo cp` hacia `~/.config/picom.conf` y `~/.config/eww` dejaba archivos de root en el HOME.
- **Escalada de privilegios:** `/root/.zshrc` era un enlace al `.zshrc` del usuario. Cualquier programa con tus permisos podía ejecutar órdenes como root.
- Código descargado sin fijar versión: `curl | sh` de rustup, un plugin bajado con `sudo wget` y compilaciones como root.
- `whichSystem.py` pasaba la IP a una shell: `8.8.8.8; orden` se ejecutaba.
- `rm -rf ~/.zshrc` y `rm -rf ~/.config/neofetch` sin backup.
- El final recomendaba `kill -9 -1`, que mata todos tus procesos sin guardar nada.

## Configuraciones que no son de XFCE

| Archivo | Pertenece a | Decisión |
|---|---|---|
| `Config/sxhkd/sxhkdrc` | bspwm | No se instala: ocuparía `Super+flechas` y `Super+números`. Terminal y Rofi pasan a atajos de XFCE |
| `Config/bin/*.sh` | Polybar (`%{F#...}`) | Se copian como antes, sin añadirlos al panel |
| `polybar/launch.sh` | Polybar | No existía: el `chmod` fallaba |
| `_JAVA_AWT_WM_NONREPARENTING`, `wmname` | bspwm | Retirados: xfwm4 no los necesita |
| `pacman_updates.yuck` (`checkupdates`) | Arch Linux | Ahora cuenta las actualizaciones de APT |
| `picom.conf` | Fork de ibhagwan | Adaptado al Picom oficial, con el mismo aspecto |

## Otros conflictos corregidos

- **EWW:** usaba `:screen`, que ya no existe, y el segundo monitor. Sin batería, brillo o `amixer` los scripts no devolvían nada.
- **Contador de CPU:** panel y EWW compartían `/tmp/.cpu_usage`, con resultados erróneos y posibles divisiones por cero.
- **Atajo `Super+C`:** llamaba a `picom_toggle`, que no existía.
- **Rofi:** pedía una fuente que el proyecto no incluye. La configuración de Kitty se conserva tal cual.
- **Findex:** `Mayúscula+Espacio` interfería al escribir. Ahora es opcional y usa `Super+Mayúscula+Espacio`.

## Qué cambia respecto al original a propósito

Se conservan todos los recursos visuales. No se aplican ajustes de **comportamiento** que no aportan aspecto y que sorprenden: foco al pasar el ratón, doble clic sin efecto en el título, cambio de escritorio al arrastrar ventanas, iconos del escritorio ocultos y xfce4-terminal como terminal predeterminada.

`kitty/`, `lsd.deb`, `Config/sxhkd` y los XML originales se retiraron del repositorio porque nada los usaba. Siguen en el historial de git.
