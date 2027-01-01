# Cómo probar el instalador

La instalación completa terminó sin errores en una máquina virtual con Kali XFCE4 (enero de 2027). Esta lista sirve para repetir la prueba tras un cambio y para revisar lo que no cubre esa instalación: desinstalar, restaurar e interrumpir.

## Preparación

1. Máquina virtual con Kali XFCE4 limpio y actualizado.
2. **Haz una instantánea (snapshot)** antes de empezar.
3. Dentro de Kali, clona el repositorio con git. No copies la carpeta desde Windows: se pierden permisos.

## Pasos, en orden

Detente en el primero que falle y guarda la salida.

**1. Sin tocar nada**

```bash
bash tests/static-check.sh
bash tests/sandbox-test.sh
./install.sh --check
./install.sh --dry-run
```

Las dos pruebas deben terminar en `RESULTADO: correcto`. Después del `--dry-run`, `~/.local/state/kalicustom441` no debe existir.

**2. Algo pequeño, ida y vuelta**

```bash
./install.sh --only fonts,gtk-theme
./install.sh --uninstall fonts,gtk-theme
```

El tema debe cambiar y volver exactamente al de antes.

**3. El panel, que es lo más delicado**

```bash
./install.sh --only fonts,gtk-theme,icons,panel
./install.sh --uninstall panel
```

Comprueba que aparecen los tres monitores (CPU, memoria, hora), Docklike y el menú, sin mensajes de error. Al desinstalar debe volver tu panel de Kali.

**4. Instalación completa y repetición**

```bash
./install.sh
./install.sh
```

La segunda vez no debe duplicar nada ni cambiar el escritorio. Cierra sesión, entra y revisa:

- [ ] Se puede iniciar sesión y LightDM muestra el tema.
- [ ] Hay un solo panel y las ventanas se mueven y cierran bien.
- [ ] Se pueden escribir `S` y `L` mayúsculas.
- [ ] `Super+Enter`, `Super+A`, `Super+S`, `Super+C` y `Super+L` funcionan.
- [ ] `Super+Espacio` abre el editor de atajos y, pulsado otra vez, lo cierra.
- [ ] En el editor, cambiar Terminal a `Super+T` avisa del conflicto, funciona al momento y «Deshacer» lo revierte.
- [ ] `kc441-guardian seguro` muestra el panel de Kali y `kc441-guardian normal` recupera el entorno.
- [ ] La pantalla se bloquea **y se desbloquea** con tu contraseña.
- [ ] `pgrep -c picom` devuelve 1.
- [ ] `find ~ -xdev -user root` no muestra archivos de la instalación.
- [ ] `xdg-open https://kali.org` y los enlaces abren LibreWolf; `dpkg -l firefox-esr` no muestra `ii`.
- [ ] `exo-open --launch TerminalEmulator` abre kitty, y la terminal principal del sistema sigue instalada.
- [ ] En Kali, `dpkg -l kali-desktop-xfce kali-desktop-core` muestra `ii` en los dos.
- [ ] El escritorio no muestra iconos.
- [ ] Una terminal nueva abre zsh con Powerlevel10k y sin errores.

**5. Interrupción y restauración**

```bash
./install.sh --uninstall eww
rm -rf ~/.cache/kalicustom441/src/eww
./install.sh --only eww             # pulsa Ctrl+C mientras compila
./install.sh --restore original
```

Tras `Ctrl+C` el escritorio debe seguir funcionando. Tras restaurar, debe quedar como al principio, salvo los paquetes instalados.

## Si algo falla

Envía el último archivo de `~/.local/state/kalicustom441/logs/` y di en qué paso ocurrió. Con `./install.sh --restore latest` o la instantánea vuelves atrás.
