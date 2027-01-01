# Debian 13

El mismo `install.sh` sirve para Kali y Debian. Detecta el sistema y cambia solo lo necesario.

> **Estado:** la instalación termina en una máquina virtual con Debian 13. Si la pantalla parpadea, prueba a apagar los efectos con `Super+C`.

## Antes de empezar

1. Instala Debian 13 con el escritorio **Xfce**.
2. Si elegiste una contraseña de root, tu usuario no puede usar `sudo`. Actívalo:

   ```bash
   su -
   apt install sudo git
   usermod -aG sudo TU_USUARIO
   ```

   Reinicia la sesión después. Si no, basta con `sudo apt install git`.
3. En la pantalla de inicio elige la sesión **Xfce**.

## Qué cambia respecto a Kali

| Pieza | Kali | Debian 13 |
|---|---|---|
| Bloqueo | Paquete `i3lock-color` | Se compila y se instala solo para tu usuario; el `i3lock` de Debian queda de respaldo |
| Medidores del panel | Ajustes en xfconf | Ajustes en archivos `.rc`, porque genmon es más antiguo |
| Terminales que se conservan | kitty y QTerminal | kitty y xfce4-terminal |
| Firefox | Necesita un paquete vacío que proteja el escritorio | Se quita directamente |
| Resumen del sistema | neofetch | fastfetch, con el mismo logo; `neofetch` sigue funcionando como alias |
| Zsh | Ya es tu shell | Actívala con `chsh -s /usr/bin/zsh` y reinicia la sesión |

## Mantenimiento

- **i3lock-color y EWW se compilan en tu equipo**: APT no los actualiza. Tras pasar a una versión nueva de Debian, recompílalos:

  ```bash
  ./install.sh --uninstall lock,eww
  rm -rf ~/.cache/kalicustom441/src/eww
  ./install.sh --only lock,eww
  ```

- **No añadas los repositorios de Kali a Debian.** Mezclarlos puede romper el sistema. Para las herramientas de Kali, usa una máquina virtual.

Las comprobaciones de [PRUEBAS.md](PRUEBAS.md) valen también aquí, salvo la de los paquetes `kali-desktop-*`.
