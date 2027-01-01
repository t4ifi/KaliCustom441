# Kali Linux Custom Setup 🐉

[![Kali Linux](https://img.shields.io/badge/Kali-Linux-557C94?style=for-the-badge&logo=kalilinux&logoColor=white)](https://www.kali.org/)
[![Shell Script](https://img.shields.io/badge/Shell_Script-121011?style=for-the-badge&logo=gnu-bash&logoColor=white)](https://www.gnu.org/software/bash/)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg?style=for-the-badge)](https://opensource.org/licenses/MIT)

Personalización de Kali Linux con XFCE4: tema Everblush, panel lateral, Kitty, ZSH con Powerlevel10k, Rofi, Picom, barra EWW y bloqueo i3lock-color.

> **Estado:** la versión 3 del instalador solo ha pasado validación estática. Pruébala antes en una máquina virtual siguiendo [docs/PRUEBAS.md](docs/PRUEBAS.md).

## Instalación

Desde una terminal dentro de tu sesión XFCE, con tu usuario normal (sin `sudo`):

```bash
git clone https://github.com/t4ifi/KaliCustom441.git
cd KaliCustom441
./install.sh --check      # comprueba el sistema
./install.sh --dry-run    # muestra lo que haría, sin cambiar nada
./install.sh
```

Necesitas Kali con XFCE 4.16 o posterior, internet y 3 GB libres. La contraseña de `sudo` se pide solo para paquetes y para LightDM. Al terminar, cierra sesión y vuelve a entrar.

## Componentes

`./install.sh --list` muestra cuáles hay y cuáles tienes instalados.

| Componente | Qué hace |
|---|---|
| `legacy` | Repara restos del instalador antiguo |
| `fonts`, `gtk-theme`, `icons`, `cursors`, `wallpapers` | Aspecto: Everblush, Nordzy Cyan Dark, Radioactive Nord, fuentes y fondos |
| `tools`, `scripts` | Herramientas de consola y scripts propios |
| `zsh`, `kitty`, `rofi`, `xfce4-terminal`, `neofetch`, `kvantum` | Shell y aplicaciones |
| `xfwm4`, `picom`, `lock`, `eww`, `panel`, `shortcuts` | Escritorio |
| `lightdm` | Pantalla de inicio de sesión |
| `root-zsh`, `findex` | Opcionales: `--with-optional` o `--only` |

```bash
./install.sh --only zsh,kitty     # solo algunos
./install.sh --skip eww           # todos menos algunos
./install.sh --keep-panels        # añade el panel sin ocultar los tuyos
```

## Atajos

| Teclas | Acción |
|---|---|
| `Super+Enter` | Kitty |
| `Super+Espacio` | Rofi |
| `Super+S` | Barra lateral EWW |
| `Super+C` | Activar o desactivar Picom |
| `Super+L` | Bloquear |
| `Super+Q` | Cerrar ventana (el tema no muestra botones) |
| `Super+1`…`9` | Cambiar de escritorio |

Si ya usabas alguna combinación, se respeta y el instalador te avisa. `--force-shortcuts` la sustituye.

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

## Cómo está organizado

- `install.sh`: opciones y orden de ejecución.
- `lib/`: logs, detección del sistema, backups, xfconf y paquetes.
- `modules/`: una función de instalación por componente.
- `templates/`: archivos generados y scripts nuevos.
- `Components/`, `Config/`, `fonts/`, `rofi/`, `scripts/`: recursos originales.
- `tests/`: validación estática y prueba del núcleo en un HOME temporal.

Más información: [diagnóstico](docs/DIAGNOSTICO.md), [pruebas](docs/PRUEBAS.md) y [solución de problemas](TROUBLESHOOTING.md).

## Vista previa

### Escritorio Principal
![Desktop](https://github.com/t4ifi/KaliCustom441/blob/main/Preview/DESK.PNG)

### Pantalla de Bloqueo
![Lockscreen](https://github.com/t4ifi/KaliCustom441/blob/main/Preview/lockscreen.PNG)

### Logout
![Logout](https://github.com/t4ifi/KaliCustom441/blob/main/Preview/logout.PNG)

### Login Personalizado
![Custom Login](https://github.com/t4ifi/KaliCustom441/blob/main/Preview/custom%20login.PNG)

### Sidebar
![Sidebar](https://github.com/t4ifi/KaliCustom441/blob/main/Preview/Sidebar.PNG)

### Wallpapers
![Wallpapers](https://github.com/t4ifi/KaliCustom441/blob/main/Preview/wallpapers.PNG)

### Cursor Personalizado
![Mouse](https://github.com/t4ifi/KaliCustom441/blob/main/Preview/mouse.PNG)

### Vista General
![Preview](https://github.com/t4ifi/KaliCustom441/blob/main/Preview/preview.PNG)

### Terminal Shell
![Shell](https://github.com/t4ifi/KaliCustom441/blob/main/Preview/shell.PNG)

## 🤝 Créditos

Este proyecto es una recopilación y mejora de configuraciones de múltiples fuentes:

- [mehedirm6244](https://github.com/mehedirm6244) - Configuraciones base
- [LinuxScoop](https://github.com/linuxscoop) - Temas y componentes
- [xJackSx](https://github.com/xJackSx/) - Configuraciones XFCE
- [Mr.Pr1ngl3s](https://github.com/MrPr1ngl3s) - Scripts y utilidades
- [S4vitar](https://github.com/s4vitar) - Inspiración y herramientas
- [ZLCube](https://github.com/zlcube) - Proyecto original base

## Licencia

MIT. Ver [LICENSE](LICENSE).
