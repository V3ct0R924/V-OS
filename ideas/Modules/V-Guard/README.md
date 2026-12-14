# V-Guard - Módulo de integridad de archivos críticos para V-OS

Distrito: **Debian 13 stable** (nombre clave *trixie*, lanzado 09/08/2025, versión actual 13.8).

**Implementado en Rust** - Binario nativo compilado para máximo rendimiento y seguridad.

## Descripción

V-Guard verifica la integridad de archivos críticos del sistema mediante:

1. **`debsums`** y **`dpkg --verify`**: comparan archivos instalados contra los checksums MD5 registrados por el gestor de paquetes Debian (`/var/lib/dpkg/info/*.md5sums`).
2. **Manifiesto propio** (`critical.files.sha256`): hashes SHA-256 de archivos críticos no gestionados por dpkg, con firma GPG opcional para garantía de seguridad real.

> **Importante de seguridad:** `debsums` y `dpkg --verify` son *integrity checks*, no *security verification*. Si un atacante tiene acceso root, puede modificar la base de datos de dpkg. Por ello, V-Guard combina ambos enfoques y recomienda firmar el manifiesto propio con GPG y almacenar la firma fuera del sistema.

## Estructura de archivos (estándar FHS de Debian 13)

```
V-Guard/
├── src/
│   ├── main.rs           # Punto de entrada CLI
│   ├── config.rs         # Carga de configuración
│   ├── error.rs          # Tipos de error
│   └── logging.rs        # Logging unificado
├── Cargo.toml            # Dependencias y metadatos
├── etc/v-guard/
│   └── v-guard.conf      # Configuración (rutas, acción, dependencias)
├── lib/systemd/system/
    ├── v-guard.service   # Servicio systemd (Type=oneshot)
    └── v-guard.timer     # Temporizador (ejecución periódica)
```

## Compilación e Instalación

```bash
# Requisitos: Rust toolchain (rustup), build-essential, pkg-config, libssl-dev
# En Debian 13: sudo apt-get install rustup build-essential pkg-config libssl-dev

# Compilar en modo release
cargo build --release

# Instalar binario
sudo cp target/release/v-guard /usr/local/sbin/v-guard

# Instalar configuración y systemd
sudo mkdir -p /etc/v-guard /var/lib/v-guard/manifests /var/log/v-guard
sudo cp etc/v-guard/v-guard.conf /etc/v-guard/v-guard.conf

sudo cp lib/systemd/system/v-guard.service /lib/systemd/system/
sudo cp lib/systemd/system/v-guard.timer /lib/systemd/system/

# Recargar systemd
sudo systemctl daemon-reload
```

## Uso

### 1. Generar manifiesto inicial

```bash
sudo v-guard --init
```

Esto crea `/var/lib/v-guard/manifests/critical.files.sha256` con los hashes SHA-256 de los archivos listados en `v-guard.conf`.

### 2. Firmar el manifiesto (recomendado)

```bash
sudo gpg --detach-sign --armor /var/lib/v-guard/manifests/critical.files.sha256
```

Guarda la firma (`.asc`) en un medio externo o inmutable.

### 3. Ejecutar verificación manual

```bash
sudo v-guard --check
```

### 4. Verificar solo la firma GPG

```bash
sudo v-guard --verify
```

### 5. Automatizar con systemd timer

```bash
# Activar el temporizador (se ejecuta diariamente a las 03:00 y 5 min después del arranque)
sudo systemctl enable --now v-guard.timer

# Ver próximas ejecuciones
systemctl list-timers v-guard.timer

# Ver logs
journalctl -u v-guard.service
tail -f /var/log/v-guard/v-guard.log
```

## Configuración (`/etc/v-guard/v-guard.conf`)

| Variable | Descripción | Valor por defecto |
|----------|-------------|-------------------|
| `V_GUARD_CRITICAL_FILES` | Array de rutas críticas a vigilar | Lista de binarios y configs de Debian 13 |
| `V_GUARD_ACTION` | Acción ante cambios: `alert` o `block` | `alert` |
| `V_GUARD_CHECK_DEBIAN_PACKAGES` | Verificar con debsums/dpkg | `true` |
| `V_GUARD_CHECK_OWN_MANIFEST` | Verificar manifiesto propio SHA-256 | `true` |

## Comandos de referencia en Debian 13

```bash
# Verificar MD5 de paquetes instalados (solo errores)
sudo debsums -s

# Verificar configuraciones modificadas
sudo debsums -ce

# Verificar integridad con dpkg (columna '5' = checksum fallido)
sudo dpkg --verify

# Listar paquetes sin archivo de checksums
sudo debsums -l

# Reinstalar paquete con archivos modificados
sudo apt-get install --reinstall <paquete>
```

## Limitaciones conocidas

- `dpkg --verify` siempre devuelve código de salida 0, incluso cuando hay cambios. V-Guard parsea su salida de texto buscando la columna `5`.
- En Debian 13 rige usrmerge: `/bin`, `/sbin`, `/lib` son symlinks a `/usr/...`. Los manifiestos deben usar rutas canónicas bajo `/usr/`.
- Algunas arquitecturas de Debian 12 ya no están soportadas en 13 (i386, armel, mipsel, mips64el).

## Soporte de Debian 13 (trixie)

- Lanzamiento: 09 de agosto de 2025
- Última actualización: 13.8, 21 de noviembre de 2026
- Soporte completo: hasta 09 de agosto de 2028
- Soporte LTS: hasta 30 de junio de 2030
