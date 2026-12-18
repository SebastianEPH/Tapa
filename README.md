# Tapa

App de la barra de menú de macOS que controla qué pasa al cerrar la tapa de la laptop:

- **Suspender en 1 hora**: con la tapa cerrada, la Mac sigue encendida una hora y luego se suspende.
- **Nunca suspender**: la Mac sigue encendida aunque cierres la tapa.
- **Suspender ahora** y **Salir** (vuelve al comportamiento normal de macOS).
- **Actualizar**: descarga e instala la última versión publicada en Releases.

También expone atajos para Siri y la app Atajos.

## Requisito: sudo sin contraseña para `pmset`

La app usa `sudo -n pmset -a disablesleep`. Crear `/etc/sudoers.d/pmset` con `sudo visudo -f /etc/sudoers.d/pmset`:

```
%admin ALL=(root) NOPASSWD: /usr/bin/pmset
```

## Instalación

- Desde Releases: descargar `Tapa.zip`, descomprimir y mover `Tapa.app` a `~/Applications`.
- Desde el código: `./instalar.sh` (requiere Xcode).

## Versiones

Cada push a `master` ejecuta el pipeline de GitHub Actions, que compila la app y publica un release `build-N`. El botón **Actualizar** compara ese número con el de la app instalada.
