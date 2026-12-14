# V-Diagnostics - Módulo de diagnóstico de salud del sistema para V-OS

Distrito: **Debian 13 stable** (nombre clave *trixie*, lanzado 09/08/2025, versión actual 13.8).

**Implementado en Rust** - Binario nativo compilado para máximo rendimiento y seguridad.

## Descripción

V-Diagnostics ejecuta el **chequeo de salud general** del sistema y devuelve **causas probables de fallos**. Analiza:

- **systemd**: estado general, unidades fallidas, unidades enmascaradas
- **journalctl**: mensajes críticos (err/crit/alert/emerg), advertencias, fallos de arranque anteriores
- **Recursos**: espacio en disco, inodos, memoria RAM, carga de CPU, temperaturas
- **Hardware**: GPU detectada, módulos de kernel gráficos, dispositivos de bloques, CPU, red

Cada hallazgo se clasifica como informativo, advertencia o error crítico, y el binario retorna un código de salida acorde (0 = OK, 1 = advertencias, 2 = errores críticos).

## Estructura de archivos (estándar FHS de Debian 13)

```
V-Diagnostics/
├── src/
│   ├── main.rs           # Punto de entrada CLI
│   ├── config.rs         # Carga de configuración
│   ├── error.rs          # Tipos de error
│   └── logging.rs        # Logging unificado
├── Cargo.toml            # Dependencias y metadatos
├── etc/v-diagnostics/
│   └── v-diagnostics.conf  # Configuración (umbrales, horas de logs, módulos)
└── lib/systemd/system/
    ├── v-diagnostics.service   # Servicio systemd (Type=oneshot)
    └── v-diagnostics.timer     # Temporizador (ejecución periódica)
```

## Compilación e Instalación

```bash
# Requisitos: Rust toolchain (rustup), build-essential, pkg-config
# En Debian 13: sudo apt-get install rustup build-essential pkg-config

# Compilar en modo release
cargo build --release

# Instalar binario
sudo cp target/release/v-diagnostics /usr/local/sbin/v-diagnostics

# Instalar configuración y systemd
sudo mkdir -p /etc/v-diagnostics /var/lib/v-diagnostics/reports /var/log/v-diagnostics
sudo cp etc/v-diagnostics/v-diagnostics.conf /etc/v-diagnostics/v-diagnostics.conf

sudo cp lib/systemd/system/v-diagnostics.service /lib/systemd/system/
sudo cp lib/systemd/system/v-diagnostics.timer /lib/systemd/system/

# Recargar systemd
sudo systemctl daemon-reload
```

## Uso

### 1. Diagnóstico completo

```bash
sudo v-diagnostics --full
```

Ejecuta todas las verificaciones y genera un reporte con timestamp en `/var/lib/v-diagnostics/reports/`.

### 2. Verificar solo systemd

```bash
sudo v-diagnostics --systemd
```

### 3. Analizar solo journalctl (últimas 24 horas por defecto)

```bash
sudo v-diagnostics --logs
```

### 4. Verificar solo recursos (disco, memoria, CPU)

```bash
sudo v-diagnostics --resources
```

### 5. Verificar solo hardware (GPU, dispositivos)

```bash
sudo v-diagnostics --hardware
```

### 6. Automatizar con systemd timer

```bash
# Activar el temporizador (se ejecuta diariamente a las 05:00 y 15 min después del arranque)
sudo systemctl enable --now v-diagnostics.timer

# Ver próximas ejecuciones
systemctl list-timers v-diagnostics.timer

# Ver logs
journalctl -u v-diagnostics.service
tail -f /var/log/v-diagnostics/v-diagnostics.log
```

## Configuración (`/etc/v-diagnostics/v-diagnostics.conf`)

| Variable | Descripción | Valor por defecto |
|----------|-------------|-------------------|
| `V_DIAGNOSTICS_LOG_HOURS` | Horas hacia atrás para analizar journalctl | `24` |
| `V_DIAGNOSTICS_DISK_THRESHOLD` | Umbral de uso de disco para alerta (%) | `90` |
| `V_DIAGNOSTICS_MEM_THRESHOLD` | Umbral de uso de memoria para alerta (%) | `90` |
| `V_DIAGNOSTICS_CHECK_SYSTEMD` | Verificar estado de systemd | `true` |
| `V_DIAGNOSTICS_CHECK_LOGS` | Analizar journalctl | `true` |
| `V_DIAGNOSTICS_CHECK_RESOURCES` | Verificar recursos del sistema | `true` |
| `V_DIAGNOSTICS_CHECK_HARDWARE` | Verificar hardware y GPU | `true` |
| `V_DIAGNOSTICS_REPORT_DIR` | Directorio para reportes | `/var/lib/v-diagnostics/reports` |
| `V_DIAGNOSTICS_MAX_REPORTS` | Número máximo de reportes a conservar | `30` |

## Códigos de salida

| Código | Significado |
|--------|-------------|
| 0 | Sin problemas detectados |
| 1 | Advertencias detectadas |
| 2 | Errores críticos detectados |

## Comandos de referencia en Debian 13

```bash
# Estado de systemd
systemctl is-system-running
systemctl --failed --no-legend

# journalctl críticos
journalctl --since "24 hours ago" --priority err --no-pager

# Espacio en disco
df -h
df -i

# Memoria
free -h

# GPU
lspci | grep -iE 'vga|3d|display'
lsmod | grep -iE 'nvidia|amdgpu|i915|nouveau'

# Carga de CPU
uptime
lscpu

# Temperaturas (si está instalado lm-sensors)
sensors
```

## Soporte de Debian 13 (trixie)

- Lanzamiento: 09 de agosto de 2025
- Última actualización: 13.8, 21 de noviembre de 2026
- Soporte completo: hasta 09 de agosto de 2028
- Soporte LTS: hasta 30 de junio de 2030
