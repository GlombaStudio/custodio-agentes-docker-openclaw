# Docker Env para Custodio

Este documento lista las variables de entorno relevantes para usar Custodio dentro de Docker.

## Regla general

Hay tres grupos:

- variables que OpenClaw ya suele tener o resolver;
- variables requeridas para GitHub;
- variables requeridas para Drive y cifrado.

No todas son obligatorias para todos los flujos.

## Variables de ruta e instalacion

### `OPENCLAW_ROOT`

Default esperado:

```bash
OPENCLAW_ROOT=/home/node/.openclaw
```

Uso:

- define donde vive la instalacion de OpenClaw;
- el instalador valida esta ruta;
- el runtime de Custodio la usa para localizar agentes, workspaces y estado global.

Quien la llena:

- normalmente nadie a mano, porque el default alcanza;
- solo hace falta setearla si tu OpenClaw vive en otra ruta.

### `EMERGENCY_ROOT`

Uso:

- define donde Custodio guarda su estado local, snapshots, catalogo y staging.

Quien la llena:

- normalmente el launcher instalado;
- no suele requerir configuracion manual.

### `CUSTODIO_INSTALL_ROOT`

Uso:

- override opcional de la ruta de instalacion del runtime de Custodio.

Quien la llena:

- solo usuarios avanzados o escenarios no estandar.

### `CUSTODIO_DATA_ROOT`

Uso:

- override opcional de la ruta de datos persistentes de Custodio.

Quien la llena:

- solo usuarios avanzados o escenarios no estandar.

### `CUSTODIO_BIN_DIR`

Uso:

- override opcional para decidir donde escribir launchers como `custodio`.

Quien la llena:

- solo si queres instalar launchers en una ruta distinta.

## Variables para GitHub

### `CUSTODIO_GITHUB_REPO`

Ejemplo:

```bash
CUSTODIO_GITHUB_REPO=https://github.com/ORG/REPO.git
```

Uso:

- repo remoto para la capa no sensible;
- permite publicar y recuperar snapshots no sensibles.

Quien la llena:

- el usuario;
- o puede quedar persistida por configuracion del wizard.

### `CUSTODIO_GITHUB_TOKEN`

Uso:

- token de GitHub para publicar, consultar y purgar el repo remoto.

Quien la llena:

- el usuario en Docker;
- no la crea Custodio.

### `CUSTODIO_GITHUB_BRANCH`

Default:

```bash
CUSTODIO_GITHUB_BRANCH=main
```

Uso:

- rama remota donde Custodio publica snapshots no sensibles.

Quien la llena:

- opcional;
- si no se define, usa `main`.

## Variables para Drive y cifrado

### `RCLONE_CONFIG_CUSTODIO_DRIVE_TYPE`

Valor esperado:

```bash
RCLONE_CONFIG_CUSTODIO_DRIVE_TYPE=drive
```

Uso:

- le dice a `rclone` que el remote `custodio_drive` es de tipo Google Drive.

Quien la llena:

- el usuario o la configuracion Docker.

### `RCLONE_CONFIG_CUSTODIO_DRIVE_TOKEN`

Uso:

- token JSON completo de Google Drive para `rclone`.

Quien la llena:

- el usuario luego del flujo de autorizacion de Drive.

### `CUSTODIO_DRIVE_TARGET`

Ejemplo:

```bash
CUSTODIO_DRIVE_TARGET=custodio_drive:openclaw-backups
```

Uso:

- target remoto donde Custodio guarda la capa sensible y global.

Quien la llena:

- el usuario;
- o queda persistida por configuracion del wizard.

### `CUSTODIO_BACKUP_PASSPHRASE`

Uso:

- passphrase para cifrar y descifrar bundles sensibles.

Quien la llena:

- el usuario en Docker;
- Custodio no la genera.

Importante:

- si la cambias, conserva la anterior si necesitas restaurar snapshots viejos.

## Variables opcionales de comportamiento

### `CUSTODIO_COLOR`

Valores utiles:

```bash
CUSTODIO_COLOR=always
CUSTODIO_COLOR=auto
CUSTODIO_COLOR=never
```

Uso:

- controla el color del wizard y del estado.

### `CUSTODIO_RCLONE_BIN`

Uso:

- permite forzar una ruta custom para `rclone`.

Quien la llena:

- solo si no queres usar el binario embebido del paquete.

### `CUSTODIO_DISCOVERY_WINDOW_DAYS`

Uso:

- ajusta la ventana reciente de discovery remoto del wizard.

Quien la llena:

- solo en tuning avanzado.

### `CUSTODIO_BACKUP_ENV_PREFIXES`

Uso:

- define que prefijos de variables exportar al bundle `runtime-env`.

Quien la llena:

- solo si queres personalizar el export de entorno sensible.

### `CUSTODIO_BACKUP_ENV_NAMES`

Uso:

- lista exacta adicional de nombres de variables a exportar.

Quien la llena:

- solo si queres tuning fino del bundle `runtime-env`.

### `CUSTODIO_ALLOW_NON_DOCKER`

Uso:

- permite bypass del check Docker del instalador.

Quien la llena:

- solo para pruebas especiales;
- no recomendado para uso normal.

## Variables que suelen llenarse desde el wizard

El wizard puede persistir o reusar:

- `CONFIG_GITHUB_REPO`
- `CONFIG_DRIVE_TARGET`
- identificador de version de passphrase
- reglas no sensibles
- retencion
- frecuencia

Eso vive en el estado local de Custodio, no reemplaza a los secretos reales de Docker.

## Variables que deben seguir viniendo del entorno Docker

Conviene que estas sigan viniendo del entorno:

- `CUSTODIO_GITHUB_TOKEN`
- `RCLONE_CONFIG_CUSTODIO_DRIVE_TOKEN`
- `CUSTODIO_BACKUP_PASSPHRASE`

Porque son sensibles.

## Minimo practico para operar completo

Para usar Custodio con GitHub + Drive + cifrado, el minimo practico es:

```bash
OPENCLAW_ROOT=/home/node/.openclaw
CUSTODIO_GITHUB_REPO=https://github.com/ORG/REPO.git
CUSTODIO_GITHUB_TOKEN=<token>
RCLONE_CONFIG_CUSTODIO_DRIVE_TYPE=drive
RCLONE_CONFIG_CUSTODIO_DRIVE_TOKEN=<json token en una linea>
CUSTODIO_DRIVE_TARGET=custodio_drive:openclaw-backups
CUSTODIO_BACKUP_PASSPHRASE=<frase larga y fuerte>
```

## Minimo practico para operar parcial

Solo no sensible:

```bash
OPENCLAW_ROOT=/home/node/.openclaw
CUSTODIO_GITHUB_REPO=https://github.com/ORG/REPO.git
CUSTODIO_GITHUB_TOKEN=<token>
```

Solo sensible:

```bash
OPENCLAW_ROOT=/home/node/.openclaw
RCLONE_CONFIG_CUSTODIO_DRIVE_TYPE=drive
RCLONE_CONFIG_CUSTODIO_DRIVE_TOKEN=<json token en una linea>
CUSTODIO_DRIVE_TARGET=custodio_drive:openclaw-backups
CUSTODIO_BACKUP_PASSPHRASE=<frase larga y fuerte>
```
