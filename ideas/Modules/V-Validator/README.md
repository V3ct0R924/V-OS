# V-Validator - Módulo de validación de configuraciones para V-OS

Distrito: **Debian 13 stable** (nombre clave *trixie*, lanzado 09/08/2025, versión actual 13.8).

**Implementado en Rust** - Binario nativo compilado para máximo rendimiento y seguridad.

## Descripción

V-Validator valida configuraciones y dependencias del sistema **antes y después de actualizar**, asegurando que el estado del sistema sea consistente y que no haya problemas de paquetes, repositorios o configuraciones críticas.

Valida:

- **Repositorios APT** (`/etc/apt/sources.list`, `/etc/apt/sources.list.d/`, claves GPG, `apt-get update`)
- **Paquetes y dependencias** (`dpkg -l`, `apt-get check`, paquetes con estado irregular)
- **Flatpak** (remotos, aplicaciones instaladas, actualizaciones pendientes)
- **Pantalla y drivers** (GPU detectada, módulos del kernel, configuración X11/Wayland, sesiones gráficas)
- **Archivos críticos de `/etc`** (fstab, hosts, resolv.conf, passwd, shadow, sshd_config, etc.)

## Estructura de archivos (estándar FHS de Debian 13)

```
V-Validator/
├── src/
│   ├── main.rs           # Punto de entrada CLI
│   ├── config.rs         # Carga de configuración
│   ├── error.rs          # Tipos de error
│   └── logging.rs        # Logging unificado
├── Cargo.toml            # Dependencias y metadatos
├── etc/v-validator/
│   └── v-validator.conf  # Configuración (archivos críticos, módulos a validar)
└── lib/systemd/system/
    ├── v-validator.service   # Servicio systemd (Type=oneshot)
    └── v-validator.timer     # Temporizador (ejecución periódica)
```

## Compilación e Instalación

```bash
# Requisitos: Rust toolchain (rustup), build-essential, pkg-config
# En Debian 13: sudo apt-get install rustup build-essential pkg-config

# Compilar en modo release
cargo build --release

# Instalar binario
sudo cp target/release/v-validator /usr/local/sbin/v-validator

# Instalar configuración y systemd
sudo mkdir -p /etc/v-validator /var/lib/v-validator/reports /var/log/v-validator
sudo cp etc/v-validator/v-validator.conf /etc/v-validator/v-validator.conf

sudo cp lib/systemd/system/v-validator.service /lib/systemd/system/
sudo cp lib/systemd/system/v-validator.timer /lib/systemd/system/

# Recargar systemd
sudo systemctl daemon-reload
```

## Uso

### 1. Validación antes de actualizar (pre-update)

```bash
sudo v-validator --pre
```

Captura el estado actual de paquetes (`dpkg -l`, `apt-mark showmanual`) y valida repositorios APT y dependencias. Guarda snapshots en `/var/lib/v-validator/reports/`.

### 2. Validación después de actualizar (post-update)

```bash
sudo v-validator --post
```

Captura el estado después de actualizar y valida repositorios, paquetes, Flatpak, pantalla/drivers y archivos críticos de `/etc`.

### 3. Validación completa (independiente de actualizaciones)

```bash
sudo v-validator --check
```

Ejecuta todas las validaciones y genera un reporte con timestamp.

### 4. Automatizar con systemd timer

```bash
# Activar el temporizador (se ejecuta diariamente a las 04:00 y 10 min después del arranque)
sudo systemctl enable --now v-validator.timer

# Ver próximas ejecuciones
systemctl list-timers v-validator.timer

# Ver logs
journalctl -u v-validator.service
tail -f /var/log/v-validator/v-validator.log
```

## Configuración (`/etc/v-validator/v-validator.conf`)

| Variable | Descripción | Valor por defecto |
|----------|-------------|-------------------|
| `V_VALIDATOR_ETC_FILES` | Array de archivos críticos de `/etc` a validar | Lista estándar de Debian 13 |
| `V_VALIDATOR_CHECK_APT` | Validar repositorios APT | `true` |
| `V_VALIDATOR_CHECK_PACKAGES` | Validar paquetes y dependencias | `true` |
| `V_VALIDATOR_CHECK_FLATPAK` | Validar configuraciones Flatpak | `true` |
| `V_VALIDATOR_CHECK_DISPLAY` | Validar pantalla y drivers | `true` |
| `V_VALIDATOR_REPORT_DIR` | Directorio para reportes | `/var/lib/v-validator/reports` |
| `V_VALIDATOR_MAX_REPORTS` | Número máximo de reportes a conservar | `30` |

## Flujo recomendado antes y después de actualizar

```bash
# 1. Antes de actualizar
sudo v-validator --pre

# 2. Realizar la actualización del sistema
sudo apt-get update
sudo apt-get upgrade

# 3. Después de actualizar
sudo v-validator --post

# 4. Comparar reportes pre/post para detectar cambios inesperados
```

## Comandos de referencia en Debian 13

```bash
# Verificar estado de paquetes
dpkg -l
apt-get check

# Listar paquetes con estado irregular
dpkg -l | grep -E '^(iU|iH|rH|rU)'

# Verificar repositorios
apt-get update

# Información de Flatpak
flatpak remotes
flatpak list
flatpak update --dry-run

# Información de GPU
lspci | grep -iE 'vga|3d|display'
lsmod | grep -iE 'nvidia|amdgpu|i915|nouveau'

# Sesiones gráficas
loginctl list-sessions
```

## Soporte de Debian 13 (trixie)

- Lanzamiento: 09 de agosto de 2025
- Última actualización: 13.8, 21 de noviembre de 2026
- Soporte completo: hasta 09 de agosto de 2028
- Soporte LTS: hasta 30 de junio de 2030
