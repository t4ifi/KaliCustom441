# KaliCustom441

[![Kali Linux](https://img.shields.io/badge/Kali-Linux-557C94?style=for-the-badge&logo=kalilinux&logoColor=white)](https://www.kali.org/)
[![Shell Script](https://img.shields.io/badge/Shell_Script-121011?style=for-the-badge&logo=gnu-bash&logoColor=white)](https://www.gnu.org/software/bash/)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg?style=for-the-badge)](https://opensource.org/licenses/MIT)

Personalización de XFCE4 para **Kali Linux** y **Debian 13**, con un solo instalador: tema Everblush, panel lateral, Kitty, ZSH con Powerlevel10k, Rofi, Picom, barra EWW y bloqueo i3lock-color.

![Escritorio](docs/preview/desktop.png)

## Instalación

Desde una terminal dentro de tu sesión XFCE, con tu usuario normal (sin `sudo`):

```bash
git clone --depth 1 https://github.com/t4ifi/KaliCustom441.git
cd KaliCustom441
./install.sh --check      # comprueba el sistema
./install.sh --dry-run    # muestra lo que haría, sin cambiar nada
./install.sh
```

Necesitas Kali o Debian 13 con escritorio XFCE, internet y 3 GB libres. El instalador detecta el sistema y se adapta; las diferencias están en [docs/DEBIAN.md](docs/DEBIAN.md). La contraseña de `sudo` se pide solo para paquetes, programas predeterminados y LightDM. Al terminar, cierra sesión y vuelve a entrar.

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

## Deshacer

```bash
./install.sh --uninstall panel,picom   # quita componentes y recupera lo anterior
./install.sh --uninstall all
./install.sh --list-backups
./install.sh --restore original        # vuelve al estado previo a la primera instalación
./install.sh --remove-packages         # quita los paquetes que instaló el proyecto
```

Backups y logs están en `~/.local/state/kalicustom441/`. Restaurar funciona también desde una consola (`Ctrl+Alt+F3`) si el escritorio no responde.

**Si usaste el instalador antiguo** y quieres recuperar tu XFCE de entonces, cierra la sesión gráfica, entra en una consola y ejecuta `./install.sh --recover-legacy`.

## Qué programas quita

- **Firefox:** se quita después de instalar LibreWolf desde su repositorio oficial. Tu perfil sigue en `~/.mozilla`. En Kali, como `kali-desktop-core` depende de Firefox, se instala el paquete vacío `kalicustom441-no-firefox` para no perder los metapaquetes del escritorio.
- **Terminales:** quedan kitty y la principal del sistema: QTerminal en Kali, xfce4-terminal en Debian. Si otro programa necesita una terminal (por ejemplo, `airgeddon` usa `xterm`), esa se conserva y el instalador te avisa.

`./install.sh --uninstall browser,terminals` reinstala lo que se quitó.

## Ajustes después de instalar

- **Fondo:** están en `~/.local/share/wallpapers`; elígelo en los ajustes del escritorio.
- **Tiempo de la barra lateral:** pon tu clave de OpenWeatherMap y tu ciudad en `~/.config/kalicustom441/weather.conf`.
- **Aplicaciones Qt:** abre `qt5ct` o `qt6ct` y elige el estilo `kvantum`.

## Cómo está organizado

| Carpeta | Contenido |
|---|---|
| `install.sh` | Opciones y orden de ejecución |
| `lib/` | Logs, detección del sistema, backups, xfconf y paquetes |
| `modules/` | Una función de instalación por componente |
| `Components/` | Temas, iconos, fuentes, fondos, panel, EWW, Picom y bloqueo |
| `Config/` | Kitty, Rofi, Powerlevel10k y utilidades de objetivo |
| `scripts/` | Editor de atajos, `screenshot` y `whichSystem.py` |
| `templates/` | Archivos que el instalador adapta a tu usuario |
| `tests/` | Validación estática y prueba del núcleo en un HOME temporal |
| `docs/` | [Estabilidad](docs/ESTABILIDAD.md), [solución de problemas](docs/SOLUCION-DE-PROBLEMAS.md), [pruebas](docs/PRUEBAS.md) y [diagnóstico de la versión 2](docs/DIAGNOSTICO.md) |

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
