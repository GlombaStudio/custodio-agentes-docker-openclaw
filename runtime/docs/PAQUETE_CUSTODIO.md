# Paquete de Custodio

## Objetivo

Este paquete crea una base local para:

- snapshot global de OpenClaw;
- snapshot no sensible por agente para GitHub;
- snapshot sensible por agente para cifrado y futura subida a Drive;
- restauracion en staging o en vivo;
- motor tecnico reutilizable para wizard, cron y futura API.

El objetivo del backup no sensible en GitHub es conservar estado fuente y operativo recuperable, no artefactos derivados ni dependencias reconstruibles.

Incluye ademas un binario local de `rclone` en:

```text
/home/node/.openclaw/workspace-custodio/vendor/rclone/current/rclone
```

## Interfaz humana principal

La entrada principal de uso humano es:

```bash
custodio wizard
```

## Formato del paquete para Docker

El paquete se construye como bundle autocontenido para instalar dentro del contenedor donde corre OpenClaw.

Archivos del instalador fuente:

```text
installer/docker/install.sh
installer/docker/upgrade.sh
installer/docker/doctor.sh
installer/docker/build-bundle.sh
installer/docker/lib/common.sh
```

Artefactos generados:

```text
dist/custodio-docker-package/
dist/custodio-docker-package-<timestamp>.tar.gz
```

## Motor tecnico interno

Ruta:

```text
/home/node/.openclaw/workspace-custodio/bin/custodio-engine
```

## Entry point principal

Ruta recomendada para tareas de configuracion:

```text
/home/node/.openclaw/workspace-custodio/custodio
```

Ejemplos rapidos:

```bash
/home/node/.openclaw/workspace-custodio/custodio status
/home/node/.openclaw/workspace-custodio/custodio drive
/home/node/.openclaw/workspace-custodio/custodio drive-vars
/home/node/.openclaw/workspace-custodio/custodio drive-check
/home/node/.openclaw/workspace-custodio/custodio wizard
```

## Comandos del instalador

### Construir bundle

```bash
./installer/docker/build-bundle.sh
```

### Verificar entorno Docker/OpenClaw antes de instalar

```bash
./dist/custodio-docker-package/doctor.sh
```

### Instalar

```bash
./dist/custodio-docker-package/install.sh
```

### Instalar limpio desde cero

```bash
./dist/custodio-docker-package/install.sh --clean-state
```

Comando recomendado desde este workspace:

```bash
/home/node/.openclaw/workspace-custodio/dist/custodio-docker-package/install.sh --clean-state
```

Instalacion limpia con purga remota opcional:

```bash
/home/node/.openclaw/workspace-custodio/dist/custodio-docker-package/install.sh --clean-state --purge-github --purge-drive
```

Advertencia:

- no ejecutar `installer/docker/install.sh` directamente desde el source;
- ese script fuente espera el runtime ya armado dentro del bundle;
- el instalador correcto para uso real es el de `dist/custodio-docker-package/install.sh`.

### Actualizar sin borrar estado local

```bash
./dist/custodio-docker-package/upgrade.sh
```

El instalador:

- valida que esta dentro de un contenedor Docker;
- valida que existe una instalacion de OpenClaw;
- instala el runtime completo de Custodio;
- crea launchers globales dentro del contenedor;
- preserva la estructura de estado bajo `emergency/`.

Con `--clean-state`:

- borra el estado previo de la instalacion de Custodio en `~/.openclaw/tools/custodio`;
- no toca variables de entorno Docker;
- permite probar el paquete como instalacion limpia del wizard.

Con `--purge-github`:

- elimina todo el contenido trackeado del repo remoto configurado para backups no sensibles.

Con `--purge-drive`:

- elimina todo el contenido remoto bajo el target Drive configurado, manteniendo la raiz del target.

## Regla de GitHub no sensible

La capa no sensible de GitHub debe contener solo:

- codigo y scripts del agente;
- documentacion;
- memoria no sensible;
- skills;
- estado no sensible del wizard;
- artefactos instalables aprobados de tamaño razonable, cuando corresponda.

No debe contener:

- `vendor/`
- mirrors locales
- caches
- `dist/` completo
- snapshots locales
- staging o restores
- archivos `.tgz`, `.enc` u otros bundles de respaldo

En Custodio, el artefacto instalable aprobado puede conservarse si forma parte del plan de recuperacion, pero las dependencias reconstruibles no deben viajar por defecto en la capa GitHub del agente.

## Discovery de backups al abrir `custodio wizard`

El runtime instalado debe poder reconstruir el catalogo de backups al iniciar el wizard, incluso despues de una reinstalacion limpia del paquete.

La apertura del wizard debe ejecutar una carga real por etapas:

1. leer configuracion efectiva;
2. escanear snapshots locales;
3. consultar GitHub si esta configurado y validado;
4. consultar Drive si esta configurado y validado;
5. reconciliar resultados por `snapshot_id`;
6. ejecutar sincronizacion incremental controlada;
7. materializar el catalogo efectivo.

### Ventana de discovery

La consulta remota no debe recorrer todo el historial por defecto.

Para poblar el catalogo inicial del wizard debe limitarse a una ventana reciente de trabajo.

Valor aprobado actualmente:

- consultar solo los ultimos `10 dias` en GitHub y Drive al abrir el wizard.

Esto es independiente de que GitHub o Drive retengan `all` como historial de backup.

El historial mas viejo sigue existiendo y puede consultarse despues bajo demanda, pero no debe cargarse completo en la apertura normal del wizard.

### GitHub

La consulta remota de GitHub no debe clonar el repositorio completo por defecto.

Debe preferirse una consulta liviana del contenido de `snapshots/` y de sus manifests, listando solo los `snapshot_id` necesarios dentro de la ventana de retencion.

La descarga de contenido completo debe quedar reservada para restauracion o inspeccion puntual.

### Drive

La consulta remota de Drive no debe descargar bundles cifrados por defecto.

Debe listarse solo la presencia de snapshots por directorio o manifest, dentro de la ventana de retencion efectiva.

La descarga real desde Drive debe ocurrir solo cuando se vaya a restaurar o verificar algo especifico.

### Sincronizacion incremental

Despues del discovery inicial, el wizard debe ejecutar una sincronizacion incremental dentro de la ventana reciente aprobada.

Debe:

- subir snapshots locales recientes que falten en GitHub o Drive;
- descargar snapshots remotos recientes que falten localmente;
- no redescargar ni resubir snapshots ya alineados y sanos;
- dejar marcados como `pendiente` los fallos de transferencia para reintento posterior.

La apertura del wizard no debe implicar:

- clonar todo GitHub;
- descargar todos los bundles de Drive;
- ni rehacer transferencias innecesarias.

### Materializacion local posterior

Cuando la sincronizacion incremental detecta snapshots recientes presentes en GitHub o Drive pero ausentes localmente, debe materializarlos en el data root instalado de Custodio y luego refrescar el catalogo:

- GitHub no sensible:
  - descargar solo los snapshots recientes faltantes;
  - guardarlos en `custodio-data/local/nonsensitive/<snapshot_id>/...`;
  - volver a reconciliar para que el origen pase de `G` a `L+G` cuando la copia local quede disponible.

- Drive sensible:
  - no bajar todo por defecto en el discovery;
  - bajar solo bundles faltantes cuando entren en la politica incremental o cuando una restauracion puntual lo requiera;
  - volver a reconciliar para reflejar `L+D` cuando la copia local quede disponible.

Esto permite que una reinstalacion limpia reconstruya un cache local util y un catalogo efectivo consistente sin depender de conservar estado viejo del paquete.

### Motor y dependencias

Este discovery debe vivir en el motor de Custodio, no depender de una integracion interactiva de Codex.

Un plugin o MCP de GitHub puede ser util para auditoria conversacional o inspeccion puntual, pero no debe ser requisito para que:

- `custodio wizard`
- cron
- o restauraciones de emergencia

funcionen dentro del contenedor.

Para Drive, la estrategia base debe seguir siendo `rclone`, no una dependencia de plugin/MCP.

## Comandos tecnicos principales

### Backup

```bash
custodio-engine backup openclaw
custodio-engine backup general
custodio-engine backup agent bob
custodio-engine backup nonsensitive all
custodio-engine backup sensitive all
```

## Matriz de destinos de backup

Esta tabla resume que crea cada modo, donde queda materializado y que capas se publican a remotos.

| Comando o modo | Capa creada | Copia local | GitHub | Drive |
| --- | --- | --- | --- | --- |
| `backup nonsensitive all` | no sensible de todos los workspaces | si | si | no |
| `backup nonsensitive <agent_id>` | no sensible del workspace del agente | si | si | no |
| `backup sensitive <agent_id>` | sensible del agente + env exportado | si | no | si |
| `backup openclaw` | sensible global de OpenClaw | si | no | si |
| `backup agent <agent_id>` | no sensible del agente + sensible del agente | si | si para la parte no sensible | si para la parte sensible |
| `backup general` | no sensible de todos los agentes + sensible global + sensible por agente | si | si para la parte no sensible | si para la parte sensible |
| `backup sensitive all` | sensible global + sensible por agente | si | no | si |

### Alineacion de los 5 flujos visibles del wizard

Los cinco flujos principales que muestra `custodio wizard` quedaron alineados con el motor tecnico y pueden auditarse uno por uno sin ambiguedad de semantica:

- `Ejecutar backup snapshot OpenClaw` usa la misma capa que `backup openclaw` y `backup sensitive openclaw`.
- `Ejecutar backup general completo` usa `backup general`, que compone `backup nonsensitive all` y, si hay passphrase, `backup sensitive all`.
- `Ejecutar backup de un agente` usa `backup agent <agent_id>`, que compone `backup nonsensitive <agent_id>` y, si hay passphrase, `backup sensitive <agent_id>`.
- `Ejecutar backup no sensible` usa exactamente la misma funcion base que la parte no sensible del backup de agente y del backup general.
- `Ejecutar backup sensible` usa exactamente la misma funcion base que la parte sensible del backup de agente y del backup general.

Salvedades de prueba:

- si no hay `passphrase`, los flujos completos generan solo la parte no sensible;
- `snapshot OpenClaw` y `backup sensible` dependen de passphrase;
- GitHub recibe la capa no sensible y Drive recibe la capa sensible.

### Regla practica

- GitHub conserva solo la capa no sensible y evolutiva.
- Drive conserva solo la capa sensible cifrada.
- La copia local conserva todas las capas generadas.
- La restauracion total prevista se compone con GitHub + Drive + copia local cuando haga falta staging o rollback.

## Resguardo automatico pre-cambio del wizard

El wizard puede crear un `resguardo automatico pre-cambio` antes de aplicar una restauracion o desplegar una version en vivo.

Su funcion es distinta de un backup normal:

- sirve como rollback rapido del estado vivo anterior;
- prioriza reversibilidad inmediata sobre optimizacion de tamano;
- no reemplaza el catalogo principal de versiones publicables.

Destino del `prechange`:

- se guarda en local;
- no se publica automaticamente a GitHub;
- no se publica automaticamente a Drive.

En la practica:

- `prechange` de agente guarda una salvaguarda local del workspace actual;
- si el modo es `full`, tambien guarda la parte sensible local del agente;
- `prechange` de `openclaw-global` guarda la salvaguarda sensible global local.

Esto significa que un `prechange` no debe usarse como prueba de que la politica normal de publicacion a GitHub o Drive esta funcionando: es una red de seguridad local del wizard.

## Auditoria recomendada de prechange

`prechange` no se prueba junto con los cinco backups normales. Conviene auditarlo aparte, porque se genera como consecuencia de una operacion de restauracion o retorno previo.

Objetivo de auditoria:

- confirmar que se crea automaticamente cuando corresponde;
- confirmar que queda solo local;
- confirmar que registra `is_prechange=yes` y `snapshot_id` con sufijo `_prechange`;
- confirmar que el retorno al estado previo usa esa salvaguarda local.

Para dispararlo no hace falta un comando especial de backup. Debe entrar por un flujo del wizard que prepare restauracion, despliegue o retorno de estado y fuerce la preservacion del estado vivo anterior. Esa auditoria debe hacerse separada de la prueba de backups normales.

### Restauracion

```bash
custodio-engine restore openclaw <snapshot_id>
custodio-engine restore agent-nonsensitive <agent_id> <snapshot_id>
custodio-engine restore agent-full <agent_id> <snapshot_id>
```

Agregar `--apply-live` para sobrescribir el destino real. Sin esa bandera, la restauracion queda preparada en staging dentro de:

```text
/home/node/.openclaw/workspace-custodio/emergency/restores/
```

### Listado

```bash
custodio-engine list all
custodio-engine list nonsensitive
custodio-engine list openclaw
custodio-engine list sensitive
custodio-engine list sensitive bob
```

### Setup de Drive

```bash
custodio-engine drive
custodio-engine drive-check
custodio-engine drive-vars
```

### Descarga tecnica desde remotos

```bash
custodio-engine fetch github <snapshot_id>
custodio-engine fetch drive openclaw <snapshot_id>
custodio-engine fetch drive <agent_id> <snapshot_id>
```

## Variables de entorno esperadas

### GitHub

- `CUSTODIO_GITHUB_REPO`
- `CUSTODIO_GITHUB_TOKEN`
- `CUSTODIO_GITHUB_BRANCH` opcional

### Cifrado

- `CUSTODIO_BACKUP_PASSPHRASE`

### Export de entorno sensible

- `CUSTODIO_BACKUP_ENV_PREFIXES`
- `CUSTODIO_BACKUP_ENV_NAMES`

Por defecto se exportan variables que empiezan por:

```text
OPENCLAW_, OPENAI_, HTTP_API_BOT_, CUSTODIO_, GITHUB_, GOOGLE_, TELEGRAM_
```

`CUSTODIO_BACKUP_PASSPHRASE` se excluye del dump para evitar un secreto circular.

### Drive

- `CUSTODIO_DRIVE_TARGET`
- `RCLONE_CONFIG_CUSTODIO_DRIVE_TYPE=drive`
- `RCLONE_CONFIG_CUSTODIO_DRIVE_TOKEN=<json>`

Recomendacion:

- usar variables Docker para el token del remote;
- no guardar `rclone.conf` con secretos dentro del workspace.

Nota actualizada: `rclone` ya quedo instalado como binario local en el workspace de Custodio. Aun falta autorizar Google Drive y definir las variables de entorno del remote.

## Destinos por defecto del instalador

Si no se redefinen variables, el instalador usa:

```text
OPENCLAW_ROOT=/home/node/.openclaw
CUSTODIO_INSTALL_ROOT=/home/node/.openclaw/tools/custodio
CUSTODIO_BIN_DIR=/home/node/.openclaw/tools/bin
```

Estos valores pueden redefinirse al ejecutar `install.sh` o `upgrade.sh`.

Motivo de este default:

- queda dentro de una ruta persistente de OpenClaw;
- evita depender de `codex-path`, que puede variar entre sesiones;
- evita depender de que `~/.local/bin` exista o no en cada shell.

## Flujo correcto para Drive en Docker sin guardar secretos en archivos

`custodio-engine drive` y `custodio drive` muestran la guia vigente. El flujo con callback local `127.0.0.1:53682` no debe usarse dentro del contenedor porque no es una via repetible desde Docker.

La via correcta es headless, siguiendo la documentacion oficial de rclone para maquinas remotas sin navegador.

1. Si no tienes `rclone` en Windows, instálalo con una de estas opciones:

```powershell
winget install Rclone.Rclone
```

o descárgalo desde:

```text
https://rclone.org/downloads/
```

2. Verifica en tu PowerShell local:

```powershell
rclone version
```

3. En tu PC local ejecuta:

```powershell
rclone authorize "drive"
```

4. Abre en el navegador de tu PC el link que muestre `rclone`.

5. Completa el login con la cuenta de Google Drive que vayas a usar para Custodio.

6. Copia SOLO el JSON del token que devuelve `rclone authorize`.
Desde la primera llave `{` hasta la última `}`.
No copies texto extra ni explicaciones.

7. Guardar en Docker estas variables:

```text
RCLONE_CONFIG_CUSTODIO_DRIVE_TYPE=drive
RCLONE_CONFIG_CUSTODIO_DRIVE_TOKEN=<json completo del token>
CUSTODIO_DRIVE_TARGET=custodio_drive:openclaw-backups
```

En esas variables:
- `drive` es texto literal.
- `custodio_drive:openclaw-backups` puede dejarse tal cual como texto literal.
- solo el valor de `RCLONE_CONFIG_CUSTODIO_DRIVE_TOKEN` es tu JSON real.

8. En Google Drive crea una carpeta exactamente llamada:

```text
openclaw-backups
```

Ese nombre debe coincidir con la parte final de:

```text
CUSTODIO_DRIVE_TARGET=custodio_drive:openclaw-backups
```

Si quieres usar otro nombre de carpeta, cambia también `CUSTODIO_DRIVE_TARGET`.

9. Define tambien:

```text
CUSTODIO_BACKUP_PASSPHRASE=<frase larga y fuerte>
```

10. Reinicia el contenedor y verifica:

```bash
custodio drive-check
```

Si `custodio drive-check` responde `directory not found`, normalmente falta crear la carpeta `openclaw-backups` en Drive.

## Criterio actual de alcance

### GitHub

Se respalda el contenido no sensible de los workspaces.

### Drive cifrado

Se preparan bundles cifrados para:

- OpenClaw global;
- `agentDir` de cada agente;
- `sessions` de cada agente;
- dump cifrado de variables de entorno seleccionadas.

## Snapshot global de OpenClaw

Hoy incluye la capa global bajo `/home/node/.openclaw` que no pertenece a workspaces ni a agentes individuales:

- `credentials/`
- `devices/`
- `identity/`
- `logs/`
- `media/`
- `plugin-skills/`
- `skill-workshop/`
- `state/`
- `workspace-attestations/`
- `openclaw.json*`

La restauracion total prevista es:

1. restaurar snapshot global de OpenClaw;
2. restaurar uno o mas agentes;
3. elegir si restaurar solo lo no sensible o el estado completo;
4. probar primero en staging si se quiere validar una version vieja sin borrar la actual.

## Limitaciones actuales

- Drive no esta conectado todavia.
- No hay API externa todavia; el backend actual esta pensado para convertirse luego en base de API.
- La restauracion en vivo reemplaza rutas objetivo, aunque primero guarda una copia previa bajo `emergency/restores/preapply-*`.
- El backup no sensible se apoya en la estructura de workspaces ya validada con `main`, `bob` y `custodio`.
