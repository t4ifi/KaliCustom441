# Estabilidad en una instalación nativa

## Qué puede fallar y qué lo protege

El proyecto no toca el kernel, los controladores ni el arranque. El gestor de ventanas, el panel y el inicio de sesión son los paquetes de Kali o Debian; aquí solo se configuran.

| Si falla | Qué ocurre |
|---|---|
| Picom no arranca | Vuelve el compositor de XFCE |
| El panel lateral no arranca | El guardián abre tu panel anterior |
| Faltan el gestor de ventanas, el escritorio o los ajustes al entrar | El guardián los inicia |
| Tres sesiones seguidas de menos de un minuto | Se activa el modo seguro |
| i3lock-color falla | Bloquea el salvapantallas de XFCE |
| EWW deja de funcionar tras una actualización | Solo se pierde la barra lateral. Para recompilarla: `./install.sh --uninstall eww`, borra `~/.cache/kalicustom441/src/eww` y `./install.sh --only eww` |
| Quedan menos de 2 GB libres | Aviso al entrar |

El guardián actúa cuando la sesión ya se ha abierto. **No protege** de un kernel o controlador gráfico defectuoso, de una actualización de Kali a medias ni de un disco averiado.

## Lo que depende de ti

Kali se actualiza de forma continua, y ese es el mayor riesgo con o sin este proyecto. Debian estable cambia mucho menos: es la mejor opción para una máquina de uso diario.

1. **Instantáneas del sistema.** Instala Timeshift (`sudo apt install timeshift`), programa una diaria y crea otra antes de cada actualización grande. Recuperan el sistema; no sustituyen una copia de tus archivos.
2. **Actualiza completo:** `sudo apt update && sudo apt full-upgrade`. Lee la lista y **no aceptes si va a quitar** `kali-desktop-xfce` (en Kali), `xfce4` o `lightdm`.
3. **No apagues durante una actualización.** Si pasó: `sudo dpkg --configure -a && sudo apt -f install`.
4. **Conserva el kernel anterior.** Si el nuevo no arranca, elige el otro en «Opciones avanzadas» de GRUB.
5. **Guarda copias de tus documentos** en otro disco.

## Si un día no entra

1. `Ctrl+Alt+F3`, inicia sesión y ejecuta `~/.local/bin/kc441-guardian seguro`.
2. Vuelve con `Ctrl+Alt+F7` e inténtalo de nuevo.
3. Si sigue igual: `./install.sh --restore original` desde la carpeta del proyecto.
4. Si no hay consola, arranca con el kernel anterior o recupera una instantánea de Timeshift desde un USB de instalación.
