# V-OS

Distro basada en Debian 13 con KDE Plasma, mas `vector-core`, un monitor escrito en Rust.
Version 0.1: la ISO todavia no se probo.

## Que trae la ISO

- KDE Plasma en espanol, teclado latinoamericano y hora de Argentina.
- El diseno de `ideas/UI`: colores, fuentes, barra, dock, terminal, arranque e inicio de sesion.
- Los 4 fondos de `ideas/V-os Wallpapers` (la carpeta `ideas` se usa al construir).
- Instalador Calamares con el nombre de V-OS.
- Programar: Python, Rust, C/C++, Git, Kate y Konsole. Diseno: Blender.
- Actualizaciones de seguridad automaticas y Flathub en la tienda de apps.
- Codecs de audio y video, y VLC.
- `vector-core` funcionando como servicio.
- "Instalar driver NVIDIA": se usa despues de instalar V-OS.
- "Diagnostico de V-OS": junta los errores en `vos-diagnostico.txt`.

## Construir la ISO en GitHub

1. Subir esta carpeta a un repositorio **publico** de GitHub (GitHub Desktop sirve).
2. En la pestana Actions, esperar a que termine "Construir ISO".
3. Descargar `captura` para ver si arranco, y `v-os-iso` para probarla.
4. Grabar la ISO en un pendrive con Rufus (se borra todo el pendrive).

Si falla, descargar `registro` o copiar el texto del paso en rojo.

## Probar

Arrancar la PC desde el pendrive en modo live. Si pide usuario: `user`, clave: `live`.
No usar el instalador hasta que el modo live funcione bien y haya una copia de
seguridad: instalar puede borrar Windows.

## vector-core

```
cargo test
cargo run -- status
```

## Carpeta `_descartado`

El proyecto anterior, guardado sin cambios. No se sube a GitHub.
