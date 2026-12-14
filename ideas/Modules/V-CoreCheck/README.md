# V-CoreCheck - Módulo dedicado a Vector Core y sus dependencias para V-OS

Distrito: **Debian 13 stable** (nombre clave *trixie*, lanzado 09/08/2025, versión actual 13.8).

**Implementado en Rust** - Binario nativo compilado para máximo rendimiento y seguridad.

## Descripción

V-CoreCheck es un módulo **aislado y dedicado únicamente a Vector Core y sus dependencias**.
Su propósito es permitir actualizar Vector Core sin tocar el resto del sistema operativo.

Verifica:

- **Estado del servicio** de Vector Core en systemd (activo, inactivo, fallido, habilitado)
- **Integridad de archivos** de Vector Core mediante hashes SHA-256 (manifiesto propio)
- **Dependencias de paquetes Debian** requeridas por Vector Core
- **Puertos en escucha** configurados para Vector Core
- **Espacio en disco** del directorio de Vector Core
- **Preparación para actualización** (manifiesto pre-update, verificación de dependencias y espacio)

## Estructura de archivos (estándar FHS de Debian 13)

```
V-CoreCheck/
├── src/
│   ├── main.rs           # Punto de entrada CLI
│   ├── config.rs         # Carga de configuración
│   ├── error.rs          # Tipos de error
│   └── logging.rs        # Logging unificado
├── Cargo.toml            # Dependencias y metadatos
├── etc/v-corecheck/
│   └── v-corecheck.conf  # Configuración (directorio, servicio, dependencias, puertos)
└── lib/systemd/system/
    ├── v-corecheck.service   # Servicio systemd (Type=oneshot)
    └── v-corecheck.timer     # Temporizador (ejecución periódica)
```

## Aislamiento del módulo

V-CoreCheck está diseñado para operar **exclusivamente dentro del directorio de Vector Core** (por defecto `/opt/vector-core/`). No modifica archivos del sistema base de Debian 13, lo que permite actualizar Vector Core de forma aislada sin afectar al resto del SO.

## Compilación e Instalación

```bash
# Requisitos: Rust toolchain (rustup), build-essential, pkg-config, libssl-dev
# En Debian 13: sudo apt-get install rustup build-essential pkg-config libssl-dev

# Compilar en modo release
cargo build --release

# Instalar binario
sudo cp target/release/v-corecheck /usr/local/sbin/v-corecheck

# Instalar configuración y systemd
sudo mkdir -p /etc/v-corecheck /var/lib/v-corecheck/reports /var/log/v-corecheck
sudo cp etc/v-corecheck/v-corecheck.conf /etc/v-corecheck/v-corecheck.conf

sudo cp lib/systemd/system/v-corecheck.service /lib/systemd/system/
sudo cp lib/systemd/system/v-corecheck.timer /lib/systemd/system/

# Recargar systemd
sudo systemctl daemon-reload
```

## Uso

### 1. Verificar estado de Vector Core

```bash
sudo v-corecheck --status
```

Ejecuta todas las verificaciones (servicio, archivos, dependencias, puertos, espacio) y genera un reporte.

### 2. Verificar solo integridad de archivos

```bash
sudo v-corecheck --check
```

Compara los archivos de Vector Core contra el manifiesto SHA-256. Si no existe manifiesto, genera uno inicial.

### 3. Verificar solo dependencias

```bash
sudo v-corecheck --deps
```

Comprueba que los paquetes Debian requeridos por Vector Core estén instalados.

### 4. Preparar entorno para actualización

```bash
sudo v-corecheck --update
```

Genera un manifiesto pre-actualización, verifica dependencias y espacio en disco antes de proceder con la actualización de Vector Core.

### 5. Automatizar con systemd timer

```bash
# Activar el temporizador (se ejecuta diariamente a las 06:00 y 20 min después del arranque)
sudo systemctl enable --now v-corecheck.timer

# Ver próximas ejecuciones
systemctl list-timers v-corecheck.timer

# Ver logs
journalctl -u v-corecheck.service
tail -f /var/log/v-corecheck/v-corecheck.log
```

## Configuración (`/etc/v-corecheck/v-corecheck.conf`)

| Variable | Descripción | Valor por defecto |
|----------|-------------|-------------------|
| `VECTOR_CORE_DIR` | Directorio de instalación de Vector Core | `/opt/vector-core` |
| `VECTOR_CORE_SERVICE` | Nombre del servicio systemd de Vector Core | `vector-core.service` |
| `VECTOR_CORE_DEPS` | Dependencias de paquetes Debian (separadas por espacio) | `libssl3 libsystemd0` |
| `VECTOR_CORE_PORTS` | Puertos en escucha de Vector Core | `8080 9090` |
| `VECTOR_CORE_STATE_DIR` | Directorio para estado y reportes | `/var/lib/v-corecheck` |
| `VECTOR_CORE_MAX_REPORTS` | Número máximo de reportes a conservar | `30` |

## Flujo de actualización aislada de Vector Core

```bash
# 1. Verificar estado antes de actualizar
sudo v-corecheck --status

# 2. Preparar entorno para actualización
sudo v-corecheck --update

# 3. Actualizar Vector Core (solo dentro de /opt/vector-core/)
#    Ejemplo: reemplazar binarios, actualizar dependencias, etc.

# 4. Verificar estado después de actualizar
sudo v-corecheck --status
```

## Comandos de referencia en Debian 13

```bash
# Estado de un servicio systemd
systemctl is-active vector-core.service
systemctl is-enabled vector-core.service
systemctl --failed --no-legend

# Verificar paquetes instalados
dpkg -s libssl3
dpkg -s libsystemd0

# Verificar puertos en escucha
ss -tlnp | grep ':8080 '

# Espacio en disco de un directorio
df -h /opt/vector-core/

# Hash SHA-256 de un archivo
sha256sum /opt/vector-core/bin/vector-core
```

## Soporte de Debian 13 (trixie)

- Lanzamiento: 09 de agosto de 2025
- Última actualización: 13.8, 21 de noviembre de 2026
- Soporte completo: hasta 09 de agosto de 2028
- Soporte LTS: hasta 30 de junio de 2030
