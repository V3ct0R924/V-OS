# V-OS

Distro basada en Debian 13 con KDE Plasma, mas `vector-core`, un monitor escrito en Rust.
Version 0.1: la ISO todavia no se probo.

## Que trae la ISO

- KDE Plasma en espanol, teclado latinoamericano y hora de Argentina.
- Aspecto de vidrio oscuro: escritorio, arranque, inicio de sesion y bloqueo.
- Instalador Calamares con el nombre de V-OS.
- Programar: Python, Rust (rustup, siempre la ultima estable, se actualiza sola cada semana), C/C++, Git, Kate y Konsole. Diseno: Blender.
- Blender y VS Code se instalan desde Flathub la primera vez que hay internet (en el sistema instalado, no en el live) y se actualizan solos todos los dias, asi siempre son la ultima version. `vos-programas estado` compara lo instalado con lo ultimo de Flathub; la lista esta en `/etc/v-os/programas.conf`.
- Actualizaciones de seguridad automaticas y Flathub en la tienda de apps.
- Codecs de audio y video, y VLC.
- `vector-core` funcionando como servicio.
- Modulos propios: V-Guard, V-Validator, V-Diagnostics y V-CoreCheck.
- "Salud del sistema": corre los cuatro y explica que encontro.
- "Instalar driver NVIDIA": se usa despues de instalar V-OS.
- "Diagnostico de V-OS": junta los errores en `vos-diagnostico.txt`.

## Construir la ISO en GitHub

1. Subir esta carpeta a un repositorio **publico** de GitHub (GitHub Desktop sirve).
2. En la pestana Actions, esperar a que termine "Construir ISO".
3. Descargar `captura` para ver si arranco, y `v-os-iso` para probarla.
4. Grabar la ISO en un pendrive con Rufus (se borra todo el pendrive).

Si falla, descargar `registro` o copiar el texto del paso en rojo.

## Actualizaciones (se configuran una sola vez)

Con esto, cada **Push** llega solo a los V-OS instalados (en el dia).

1. En tu PC: doble clic en `herramientas/crear-clave.bat`.
2. En GitHub: Settings > Secrets and variables > Actions > New repository secret.
   Nombre `VOS_CLAVE_GPG`, valor: pegar.
3. En GitHub: Settings > Pages > Source: **GitHub Actions**.
4. Push (o Actions > "Construir ISO" > Run workflow).

Hacelo **antes de instalar V-OS en el disco**: una ISO armada sin la clave no sabe
donde buscar actualizaciones.

- Guarda una copia de la clave. Si se pierde, los V-OS instalados dejan de aceptar
  actualizaciones nuevas.
- Quien entre a tu cuenta de GitHub puede mandar programas a tus PCs: activa la
  verificacion en dos pasos.

| Paquete | Contiene |
|---|---|
| `vector-core` | Vector Core y V-CoreCheck |
| `vos-modulos` | V-Guard, V-Validator, V-Diagnostics, sus tareas automaticas y avisos |
| `vos-escritorio` | Tema, widgets, fondos, fuentes, arranque e inicio de sesion |
| `vos` | Instala los tres y conecta las actualizaciones |

## Probar

Arrancar la PC desde el pendrive en modo live. Si pide usuario: `user`, clave: `live`.
No usar el instalador hasta que el modo live funcione bien y haya una copia de
seguridad: instalar puede borrar Windows.

## Escritorio

Barra, dock, lanzador, avisos, bordes de ventana, Alt+Tab y pantalla de bloqueo siguen
`ideas/UI`. La decoracion de ventanas se genera con `python herramientas/decoracion.py`.

## Si el arranque se traba

El arranque muestra los mensajes a proposito (sin `quiet splash`) mientras se prueba en
PCs reales: una foto de las ultimas lineas dice donde quedo.

## vector-core

```
cargo test
cargo run -- status
```

## Modulos

Corren solos en segundo plano. Si aparece un error, sale un aviso en el momento.

| Nivel | Cada cuanto | Que mira |
|---|---|---|
| Vigilancia | 10 minutos | Disco casi lleno, temperatura peligrosa y errores graves del nucleo |
| Superficial | Dia | Servicios, registro actual, disco y memoria, archivos criticos, repositorios |
| Profundo | Semana | Lo anterior, mas todos los paquetes, dependencias, hardware y salud de los discos |

La unica medida automatica: con el disco al 95% borra descargas de apt y registro
viejo del sistema. Nunca toca tus archivos ni apaga programas.

Usando solo el pendrive live, todo esto empieza de cero en cada arranque: no hay
historial y el chequeo semanal practicamente no llega a correr.

| Orden | Que hace |
|---|---|
| `sudo vos-salud` | Los cuatro chequeos juntos, a fondo |
| `sudo v-diagnostics --profundo` | Servicios, registro (con causas probables), disco, memoria, video |
| `sudo v-validator` | Repositorios, dependencias, fstab, sudo, Flathub, NVIDIA |
| `sudo v-guard` | Archivos criticos modificados, borrados o nuevos |
| `sudo v-guard init` | Aceptar el estado actual despues de un cambio tuyo |
| `sudo v-corecheck` | Vector Core: programa, configuracion, bibliotecas y servicio |
| `sudo v-corecheck update ARCHIVO` | Cambiar Vector Core, con vuelta atras automatica |

V-Validator ademas anota en `/var/lib/v-os/v-validator/cambios.log` que paquetes
cambia cada actualizacion. V-Guard avisa pero **no bloquea** cambios, y alguien con
acceso root podria alterar tambien su referencia (se puede firmar con GPG).

Las ideas originales siguen en `ideas/Modules`; los programas estan en `crates/`.

## Carpeta `_descartado`

El proyecto anterior, guardado sin cambios. No se sube a GitHub.
