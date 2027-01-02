# Changelog

Todos los cambios notables en este proyecto serán documentados aquí.

## [4.0.0] - 2027-01-02

### Cambiado
- Todo usa ya el nombre NexoraSys: los comandos pasan de `kc441-…` a `nexora-…` y las carpetas de `kalicustom441` a `nexorasys`. `./install.sh` actualiza las instalaciones anteriores y conserva backups, atajos y archivos editados.

### Corregido
- Si APT está ocupado (por ejemplo, con las actualizaciones automáticas), el instalador espera hasta 5 minutos en lugar de fallar.
- Si una descarga falla, actualiza la lista de paquetes y lo intenta otra vez.
- Los errores muestran su motivo en pantalla, y el resumen indica cómo reintentar solo lo que falló.

## [3.4.1] - 2027-01-01

### Corregido
- Si el programa `gitstatusd` queda vacío (por ejemplo, tras un apagado brusco), la terminal lo borra para que Powerlevel10k lo descargue de nuevo, en lugar de mostrar «gitstatus failed to initialize» en cada arranque.

## [3.4.0] - 2027-01-01

### Cambiado
- El proyecto pasa a llamarse **NexoraSys** (antes KaliCustom441). Los comandos y carpetas internos no cambian, así que las instalaciones existentes siguen funcionando.
- README reorganizado.

## [3.3.1] - 2027-01-01

### Corregido
- Debian: los escritorios del panel muestran números en lugar de un nombre cortado.
- Debian: ya no suena el pitido del altavoz interno al cerrar sesión.

## [3.3.0] - 2027-01-01

### Añadido
- Compatibilidad con Debian 13 en el mismo `install.sh`. Ver [docs/DEBIAN.md](docs/DEBIAN.md).
- El bloqueo prueba `i3lock` antes de recurrir a `loginctl`, que no avisa si nadie bloquea.

## [3.2.0] - 2027-01-01

### Añadido
- Editor gráfico de atajos (`Super+Espacio`).
- `guardian`: comprueba el escritorio al entrar, activa un modo seguro tras tres sesiones fallidas y avisa si falta disco.

### Cambiado
- Rofi pasa a `Super+A`.
- Reinstalar ya no vuelve a crear atajos que hayas cambiado o quitado, salvo con `--force`.

## [3.1.0] - 2027-01-01

### Añadido
- `browser`: LibreWolf como navegador predeterminado; quita Firefox sin afectar a los metapaquetes de Kali.
- `terminals`: kitty como terminal predeterminada; quita las demás, salvo QTerminal.
- `desktop-icons`: oculta los iconos del escritorio.
- Desinstalar o restaurar reinstala los programas que se quitaron.

### Eliminado
- Componente `xfce4-terminal`: esa terminal ya no forma parte del proyecto.

## [3.0.0] - 2027-01-01

Instalador reconstruido.

### Añadido
- Instalación por componentes, simulación, backups con fecha, restauración y desinstalación.
- Deshacer automático si un componente falla o la instalación se interrumpe.
- Panel con identificadores propios: los paneles del usuario no se modifican.
- Picom vuelve al compositor de XFCE si no arranca.

### Cambiado
- Ajustes de XFCE mediante xfconf, uno a uno; ya no se copia `~/.config/xfce4`.
- `.zshrc`, `.Xresources`, `gtk.css` y `kitty.conf` reciben un bloque delimitado en vez de reemplazarse. `.profile` no se toca.
- Picom, Docklike, lsd y kitty se instalan desde los repositorios de Kali.
- Barra lateral con `Super+S` y bloqueo con `Super+L` (antes `Mayúscula+S` y `Mayúscula+L`).

### Corregido
- CPU, memoria y hora del panel: el dato va debajo del icono y ya no se corta.

### Eliminado del repositorio
- Programas incluidos que Kali ya empaqueta: `kitty/` y `lsd.deb`.
- Configuración que no se usaba: `Config/sxhkd`, los XML de XFCE, `.zshrc` y `.profile` antiguos.
- Fuentes «Windows Compatible», iconos sin uso y el submódulo `Radioactive-nord`, que el instalador descarga.
- `pre-check.sh` y `docklike.sh`: usa `./install.sh --check` y `./install.sh --only panel`.
- `Manual.txt`, `INSTALL_IMPROVEMENTS.md` y `RESUMEN_FINAL.md`: lo vigente está en el README.

### Reorganizado
- `fonts/`, `rofi/`, `.p10k.zsh*` y `Preview/` pasan a `Components/`, `Config/` y `docs/`.

## [2.0.0] - 2025-10-25

### 🎉 Nueva versión mejorada

### ✅ Correcciones Críticas
- **Corregidas rutas de Wallpaper**: Ahora usa `Components/wallpapers` correctamente
- **Eliminada duplicación de Picom**: Solo una instalación en lugar de dos
- **Corregido uso de sudo**: Removido sudo innecesario en archivos de usuario
- **Corregidas rutas en docklike.sh**: Ahora usa rutas relativas correctamente
- **Actualizado Manual.txt**: Rutas dinámicas en lugar de hardcoded `/home/kali/`
- **Agregado .p10k.zsh-root**: Archivo faltante ahora incluido

### 🆕 Nuevas Características
- **pre-check.sh**: Script de verificación pre-instalación
  - Verifica requisitos del sistema
  - Comprueba espacio en disco
  - Valida conexión a internet
  - Verifica archivos necesarios
  
- **Logging mejorado**: Sistema de logs completo
  - `install.log`: Log de instalación completa
  - `install_errors.log`: Solo errores
  - Mensajes con colores para mejor UX
  
- **Manejo de errores robusto**: Verificación en cada paso
- **Interfaz visual mejorada**: Con colores y símbolos Unicode

### 📝 Documentación
- **README.md**: Completamente reescrito
  - Estructura moderna con badges
  - Instrucciones claras
  - Sección de troubleshooting
  - Lista completa de componentes
  
- **TROUBLESHOOTING.md**: Nueva guía de solución de problemas
  - Problemas comunes y soluciones
  - Guías paso a paso
  - FAQ
  
- **LICENSE**: Archivo de licencia MIT agregado
- **.gitignore**: Agregado para ignorar logs y temporales

### 🔧 Mejoras
- Mejor organización del código
- Funciones reutilizables
- Mensajes más descriptivos
- Mejor experiencia de usuario
- Proceso más robusto

### 🐛 Correcciones de Bugs
- Carpeta `Wallpaper` no existente → Corregido a `Components/wallpapers`
- Archivo `ManualSteps.txt` no existente → Corregido a `Manual.txt`
- Comando peligroso `kill -9 -1` → Removido del script automático
- Rutas hardcoded `/home/kali/` → Cambiadas a variables dinámicas
- Uso incorrecto de `sudo` en archivos de usuario → Corregido

---

## [1.0.0] - Versión Original

### Características Iniciales
- Script básico de instalación
- Configuración de XFCE4
- Instalación de temas y componentes
- Configuración de terminal

### Problemas Conocidos
- Múltiples errores en rutas
- Duplicación de instalación de Picom
- Falta de manejo de errores
- Documentación incompleta
