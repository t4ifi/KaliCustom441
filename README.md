# NexoraSys

**Un escritorio XFCE minimalista, oscuro y reversible para Kali Linux y Debian 13.**

[![Kali Linux](https://img.shields.io/badge/Kali-Linux-557C94?style=for-the-badge&logo=kalilinux&logoColor=white)](https://www.kali.org/)
[![Debian 13](https://img.shields.io/badge/Debian-13-A81D33?style=for-the-badge&logo=debian&logoColor=white)](https://www.debian.org/)
[![XFCE](https://img.shields.io/badge/XFCE-4.20-2284F2?style=for-the-badge&logo=xfce&logoColor=white)](https://www.xfce.org/)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg?style=for-the-badge)](LICENSE)

![Escritorio](docs/preview/desktop.png)

## Qué incluye

- **Un solo instalador para Kali y Debian.** Detecta el sistema y se adapta.
- **Aspecto coherente:** tema Everblush, iconos Nordzy Cyan Dark, cursores Radioactive Nord, panel lateral, barra EWW y bloqueo i3lock-color.
- **Terminal lista para usar:** Kitty y ZSH con Powerlevel10k, alias y funciones.
- **Editor gráfico de atajos,** con `Super+Espacio`.
- **Reversible:** guarda cada archivo y ajuste antes de cambiarlo, y deshace solo lo que falle.
- **Guardián:** repara el escritorio al iniciar sesión y ofrece un modo seguro.

## Instalación

Necesitas Kali o Debian 13 con escritorio XFCE, internet y 3 GB libres. En Debian, lee antes [docs/DEBIAN.md](docs/DEBIAN.md).

> **El instalador quita programas:** Firefox y las terminales que no sean Kitty o la principal del sistema. Para conservarlos, añade `--skip browser,terminals`. Ver [Qué programas quita](#qué-programas-quita).

**1. Actualiza el sistema** y reinicia si se instaló un núcleo nuevo. Con paquetes antiguos, Kitty y otros programas pueden no instalarse:

```bash
sudo apt update && sudo apt full-upgrade
sudo apt install git
```

**2. Instala NexoraSys** desde una terminal dentro de tu sesión XFCE, con tu usuario normal (sin `sudo`):

```bash
git clone --depth 1 https://github.com/t4ifi/NexoraSys.git
cd NexoraSys
./install.sh --check      # comprueba el sistema
./install.sh --dry-run    # muestra lo que haría, sin cambiar nada
./install.sh
```

La contraseña de `sudo` se pide solo para paquetes, programas predeterminados y LightDM. La barra EWW se compila y tarda varios minutos.

**3. Cierra sesión y vuelve a entrar.**

Si es tu equipo principal, pruébalo antes en una máquina virtual o crea un punto de restauración con Timeshift.

## Actualizar

Dentro de la carpeta del proyecto:

```bash
git pull
./install.sh
```

Se conservan tus atajos y los archivos que hayas editado. Si uno de ellos cambia también en el proyecto, se instala la versión nueva y la tuya queda en el backup.

**Si lo instalaste como KaliCustom441**, el nombre anterior, estos mismos pasos cambian los comandos (`kc441-…` a `nexora-…`) y las carpetas al nombre nuevo, sin perder backups, atajos ni ajustes.

## Atajos

| Teclas | Acción |
|---|---|
| `Super+Enter` | Kitty |
| `Super+Espacio` | **Editor de atajos** |
| `Super+A` | Rofi: buscar aplicaciones |
| `Super+S` | Barra lateral EWW |
| `Super+C` | Activar o desactivar Picom |
| `Super+L` | Bloquear |
| `Super+Q` | Cerrar ventana (el tema no muestra botones) |
| `Super+1`…`9` | Cambiar de escritorio |

Si ya usabas alguna combinación, se respeta y el instalador te avisa. `--force-shortcuts` la sustituye.

Para cambiarlos, pulsa `Super+Espacio`, elige una acción y pulsa las teclas nuevas. El editor avisa si ya están en uso, permite deshacer y no deja usar letras sueltas, que te impedirían escribir. Con `+` añades atajos para cualquier programa.

## Componentes

`./install.sh --list` muestra cuáles hay y cuáles tienes instalados.

| Componente | Qué hace |
|---|---|
| `legacy` | Repara restos del instalador antiguo |
| `fonts`, `gtk-theme`, `icons`, `cursors`, `wallpapers` | Aspecto: Everblush, Nordzy Cyan Dark, Radioactive Nord, fuentes y fondos |
| `tools`, `scripts` | Herramientas de consola y scripts propios |
| `zsh`, `kitty`, `rofi`, `neofetch` (o fastfetch), `kvantum` | Shell y aplicaciones |
| `browser` | LibreWolf como navegador predeterminado. **Quita Firefox** |
| `terminals` | Kitty como terminal predeterminada. **Quita las demás**, salvo la principal del sistema |
| `xfwm4`, `picom`, `lock`, `eww`, `panel`, `shortcuts`, `desktop-icons` | Escritorio, sin iconos |
| `guardian` | Repara el escritorio al entrar y ofrece un modo seguro |
| `lightdm` | Pantalla de inicio de sesión |
| `root-zsh`, `findex` | Opcionales: `--with-optional` o `--only` |

```bash
./install.sh --only zsh,kitty     # solo algunos
./install.sh --skip eww           # todos menos algunos
./install.sh --skip browser,terminals   # conserva Firefox y tus terminales
./install.sh --keep-panels        # añade el panel sin ocultar los tuyos
```

## Qué programas quita

- **Firefox:** se quita después de instalar LibreWolf desde su repositorio oficial. Tu perfil sigue en `~/.mozilla`. En Kali, como `kali-desktop-core` depende de Firefox, se instala el paquete vacío `nexorasys-no-firefox` para no perder los metapaquetes del escritorio.
- **Terminales:** quedan kitty y la principal del sistema: QTerminal en Kali, xfce4-terminal en Debian. Si otro programa necesita una terminal (por ejemplo, `airgeddon` usa `xterm`), esa se conserva y el instalador te avisa.

`./install.sh --uninstall browser,terminals` reinstala lo que se quitó.

## Ajustes después de instalar

- **Fondo:** están en `~/.local/share/wallpapers`; elígelo en los ajustes del escritorio.
- **Tiempo de la barra lateral:** pon tu clave de OpenWeatherMap y tu ciudad en `~/.config/nexorasys/weather.conf`.
- **Aplicaciones Qt:** abre `qt5ct` o `qt6ct` y elige el estilo `kvantum`.

## Deshacer

```bash
./install.sh --uninstall panel,picom   # quita componentes y recupera lo anterior
./install.sh --uninstall all
./install.sh --list-backups
./install.sh --restore original        # vuelve al estado previo a la primera instalación
./install.sh --remove-packages         # quita los paquetes que instaló el proyecto
```

Backups y logs están en `~/.local/state/nexorasys/`. Restaurar funciona también desde una consola (`Ctrl+Alt+F3`) si el escritorio no responde.

**Si usaste el instalador antiguo** y quieres recuperar tu XFCE de entonces, cierra la sesión gráfica, entra en una consola y ejecuta `./install.sh --recover-legacy`.

## Si algo falla

El resumen final indica qué componente falló, y el motivo aparece más arriba. Sus cambios se deshacen solos y el resto queda instalado. Para reintentar solo ese:

```bash
./install.sh --only kitty
```

Si el escritorio no responde, abre una consola con `Ctrl+Alt+F3`, entra con tu usuario y usa el guardián:

```bash
~/.local/bin/nexora-guardian seguro   # panel y aspecto del sistema, sin Picom
~/.local/bin/nexora-guardian normal   # vuelve a NexoraSys
~/.local/bin/nexora-guardian estado   # muestra qué está funcionando
```

Más ayuda en [solución de problemas](docs/SOLUCION-DE-PROBLEMAS.md) y [estabilidad](docs/ESTABILIDAD.md). Si abres un [issue](https://github.com/t4ifi/NexoraSys/issues), adjunta el último archivo de `~/.local/state/nexorasys/logs/`; revísalo antes, porque incluye tu nombre de usuario.

## Capturas

| Inicio de sesión | Bloqueo |
|---|---|
| ![Inicio de sesión](docs/preview/login.png) | ![Bloqueo](docs/preview/lockscreen.png) |

| Cierre de sesión | Barra lateral |
|---|---|
| ![Cierre de sesión](docs/preview/logout.png) | ![Barra lateral](docs/preview/sidebar.png) |

| Fondos | Cursor |
|---|---|
| ![Fondos](docs/preview/wallpapers.png) | ![Cursor](docs/preview/cursor.png) |

| Ventanas en el panel | Prompt |
|---|---|
| ![Docklike](docs/preview/docklike.png) | ![Prompt](docs/preview/shell.png) |

## Cómo está organizado

| Carpeta | Contenido |
|---|---|
| `install.sh` | Opciones y orden de ejecución |
| `lib/` | Logs, detección del sistema, backups, xfconf, paquetes y cambio de nombre |
| `modules/` | Una función de instalación por componente |
| `Components/` | Temas, iconos, fuentes, fondos, panel, EWW, Picom y bloqueo |
| `Config/` | Kitty, Rofi, Powerlevel10k y utilidades de objetivo |
| `scripts/` | Editor de atajos, `screenshot` y `whichSystem.py` |
| `templates/` | Archivos que el instalador adapta a tu usuario |
| `tests/` | Validación estática y prueba del núcleo en un HOME temporal |
| `docs/` | [Debian](docs/DEBIAN.md), [estabilidad](docs/ESTABILIDAD.md), [solución de problemas](docs/SOLUCION-DE-PROBLEMAS.md), [pruebas](docs/PRUEBAS.md) y [diagnóstico de la versión 2](docs/DIAGNOSTICO.md) |

## Créditos

Este proyecto es una recopilación y mejora de configuraciones de múltiples fuentes:

- [mehedirm6244](https://github.com/mehedirm6244) - Configuraciones base
- [LinuxScoop](https://github.com/linuxscoop) - Temas y componentes
- [xJackSx](https://github.com/xJackSx/) - Configuraciones XFCE
- [Mr.Pr1ngl3s](https://github.com/MrPr1ngl3s) - Scripts y utilidades
- [S4vitar](https://github.com/s4vitar) - Inspiración y herramientas
- [ZLCube](https://github.com/zlcube) - Proyecto original base

## Licencia

MIT. Ver [LICENSE](LICENSE).
