# Especificacion Aplicable de `custodio wizard`

## Proposito

Definir una interfaz unica, consistente y operable para Custodio.

La entrada principal de uso humano debe ser:

```bash
custodio wizard
```

Todo el sistema de configuracion, backup, restauracion, navegacion de versiones y verificacion debe quedar accesible desde ese unico punto de entrada.

Los comandos tecnicos internos pueden existir como motor de implementacion, pero no son la interfaz principal de Victor.

## Objetivo operativo

Custodio debe permitir:

- configurar y reconfigurar GitHub, Drive, cifrado, retencion y frecuencia;
- ejecutar backups globales y por agente;
- restaurar OpenClaw completo, un agente completo o solo la capa no sensible;
- navegar entre versiones sin perder el estado actual;
- fijar una version como referencia estable despues de probarla en OpenClaw real;
- volver al estado actual vivo previo o a otra version especifica;
- conservar trazabilidad y seguridad sin guardar secretos en archivos del workspace.

## Principios de diseno

### Entrada unica

- La interfaz principal es `custodio wizard`.
- `custodio --help` y `custodio wizard --help` deben explicar el uso general.
- Cada submenu debe ofrecer ayuda contextual breve.

### Separacion por ambito

Custodio maneja dos ambitos independientes:

- `openclaw-global`
- `agent/<agentId>`

Cada ambito tiene su propio historial y su propio estado de versiones.

### Separacion por sensibilidad

- GitHub conserva la capa no sensible y evolutiva.
- Drive cifrado conserva la capa sensible y operativa.
- La suma de GitHub + Drive debe permitir reconstruccion total.

### Seguridad

- Los secretos viven en Docker/env, nunca en archivos del workspace.
- Toda operacion destructiva o de sobrescritura debe requerir confirmacion explicita.
- Antes de sobrescribir un ambito vivo se debe crear un resguardo automatico pre-cambio.

### Navegacion segura de versiones

- Debe ser posible probar versiones en vivo.
- Debe ser posible confirmar una version como referencia estable.
- Debe ser posible volver al estado actual vivo previo o a otra version del catalogo.
- El usuario no necesita inspeccionar carpetas de staging para decidir si una version sirve.

## Vocabulario canonico

### Snapshot historico

Una foto guardada de un ambito en un momento dado.

Puede ser:

- global;
- de agente;
- no sensible;
- sensible;
- completo.

### Estado actual vivo

El estado que esta corriendo y siendo usado realmente en este momento en el ambito.

Puede contener cambios posteriores al ultimo backup.

Es la referencia principal desde la cual parte el usuario al abrir el wizard.

### Ultimo snapshot

La ultima copia guardada del ambito.

Puede ser anterior al estado actual vivo si hubo trabajo despues del backup.

### Ultima version restaurable

El snapshot mas nuevo que tiene todas las piezas necesarias y sanas para restauracion segun el tipo solicitado.

Puede variar por modalidad:

- local no sensible;
- local sensible;
- remota no sensible;
- remota sensible;
- restauracion completa.

### Version confirmada

Version que el usuario decide marcar explicitamente como referencia estable.

Es opcional y no reemplaza el concepto de estado actual vivo.

### Version actualmente desplegada

La version que esta corriendo en este momento en el ambito.

En condiciones normales coincide con el estado actual vivo.

Durante una prueba puede ser una version historica desplegada temporalmente.

### Version en prueba

Una version desplegada temporalmente para validacion.

No reemplaza automaticamente al estado actual vivo como referencia definitiva.

### Resguardo automatico pre-cambio

Snapshot creado automaticamente antes de sobrescribir un ambito vivo.

No debe presentarse como version candidata principal del catalogo, sino como salvaguarda de reversibilidad.

## Modelo de estado por ambito

Cada ambito debe persistir metadatos propios:

- `scope_id`
- `scope_type`
- `current_live_state_ref`
- `current_deployed_snapshot_id`
- `last_snapshot_id`
- `last_restorable_snapshot_id`
- `current_confirmed_snapshot_id`
- `last_prechange_snapshot_id`
- `last_operation`
- `last_successful_backup_at`
- `last_successful_restore_at`
- `retention_days_effective`
- `frequency_effective`
- `github_enabled`
- `drive_enabled`

## Catalogo de versiones

Cada snapshot/version debe registrar al menos:

- `snapshot_id`
- `scope_id`
- `scope_type`
- `created_at`
- `kind`
- `sensitivity`
- `origin`
- `label`
- `notes`
- `is_live_reference`
- `is_last_snapshot`
- `is_last_restorable`
- `is_confirmed`
- `is_currently_deployed`
- `is_prechange_safeguard`
- `manifest_path`
- `github_ref` cuando aplique
- `drive_ref` cuando aplique

## Discovery del catalogo al iniciar el wizard

Antes de abrir el menu principal, `custodio wizard` debe ejecutar una carga inicial real del estado de backups.

Esta carga no debe depender solo del catalogo persistido previo. Debe reconciliar lo que existe realmente en cada backend permitido.

### Etapas de carga

1. cargar configuracion efectiva;
2. escanear snapshots locales;
3. consultar snapshots remotos de GitHub cuando GitHub este configurado y validado;
4. consultar snapshots remotos de Drive cuando Drive este configurado y validado;
5. reconciliar resultados por `snapshot_id` y por ambito;
6. ejecutar sincronizacion incremental controlada;
7. materializar el catalogo efectivo y abrir el wizard.

### Pantalla de carga

Antes del menu raiz debe mostrarse una pantalla de progreso real con etapas como:

- `Cargando configuracion`
- `Escaneando backups locales`
- `Consultando GitHub`
- `Consultando Drive`
- `Reconstruyendo catalogo`
- `Sincronizando pendientes`
- `Abriendo wizard`

Cada etapa debe reflejar:

- `ok`
- `omitido`
- `error`
- cantidad resumida de snapshots cuando aplique
- acciones realizadas cuando aplique:
  - `subidos`
  - `descargados`
  - `sin cambios`
  - `pendientes`

### Ventana de discovery

El discovery al abrir el wizard no debe recorrer todo el historial remoto por defecto.

Debe consultar solo una ventana reciente de trabajo para poblar el catalogo inicial del wizard.

Valor aprobado actualmente:

- consultar los ultimos `10 dias` en:
  - GitHub no sensible;
  - Drive sensible;
  - y cualquier futura consulta remota equivalente.

Esto es independiente de que el backend remoto conserve mas historial.

Si GitHub o Drive retienen `all`, el historial anterior a esos `10 dias` sigue existiendo, pero no necesita cargarse completo al abrir el wizard. Puede consultarse despues bajo demanda si Victor quiere navegar mas atras.

### Fuente de verdad

La fuente de verdad del estado de backups debe ser:

- existencia real en local;
- existencia real en GitHub;
- existencia real en Drive.

El catalogo persistido local debe funcionar como cache y resumen materializado, pero debe poder regenerarse al iniciar el wizard.

### GitHub: consulta sin clonar ni descargar todo

La consulta remota de GitHub no debe clonar el repositorio completo por defecto.

La estrategia preferida es:

- consultar el branch configurado;
- inspeccionar la carpeta `snapshots/` y sus manifests por API o consulta liviana;
- listar solo los `snapshot_id` dentro de la ventana de retencion efectiva;
- descargar contenido solo cuando se necesite restaurar o inspeccionar en detalle.

El clonado completo del mirror local puede existir solo como cache opcional o fallback tecnico, no como comportamiento normal de apertura del wizard.

### Drive: consulta sin descargar bundles

La consulta remota de Drive no debe descargar archivos cifrados por defecto.

La estrategia preferida es:

- listar directorios remotos de snapshots por ambito;
- filtrar por ventana de retencion efectiva;
- registrar disponibilidad remota sensible por `snapshot_id`;
- descargar bundles solo cuando se necesite restaurar o verificar algo puntual.

### Reconciliacion por `snapshot_id`

La reconciliacion debe producir por snapshot y por ambito:

- presencia local no sensible;
- presencia GitHub no sensible;
- presencia local sensible;
- presencia Drive sensible;
- estado `completo`, `parcial`, `faltante` o `restaurable`;
- pendientes de subida si los hubiera;
- ultima restaurable y ultimo backup por ambito.

### Sincronizacion incremental al abrir el wizard

Despues del discovery y de la reconciliacion inicial, el wizard debe ejecutar una sincronizacion incremental controlada.

Esta sincronizacion no debe ser una subida o descarga ciega de todo el remoto.

Debe hacer solo lo siguiente, dentro de la ventana de discovery aprobada:

- si existe un snapshot local que deberia estar en GitHub o Drive y no esta en el remoto correspondiente, intentar subirlo;
- si existe un snapshot remoto dentro de la ventana activa y no existe localmente, descargarlo;
- si el snapshot ya existe y esta sano en local y remoto, no volver a transferirlo;
- si una transferencia falla, dejarla marcada como `pendiente` y continuar.

### Objetivo de la sincronizacion incremental

La apertura del wizard debe tender a converger local y remoto, sin hacer trabajo redundante.

El resultado esperado es:

- reintento automatico de pendientes;
- recuperacion local incremental de snapshots recientes faltantes;
- estado consistente entre local, GitHub y Drive dentro de la ventana reciente de trabajo.
- refresco del catalogo despues de cada sincronizacion para que los origenes visibles reflejen copias materializadas en local (`L+G`, `L+D`) y no solo presencia remota.

### Discovery versus descarga

Debe distinguirse explicitamente entre:

- `discovery`:
  - saber que snapshots existen y donde;
  - sin descargar contenido completo;
- `sync incremental`:
  - bajar o subir solo lo faltante dentro de la ventana activa;
- `restore/fetch puntual`:
  - descargar contenido cuando una restauracion o inspeccion detallada lo requiera.

Abrir el wizard no debe significar clonar GitHub completo ni descargar todos los bundles de Drive.

### Reinstalacion limpia

Una reinstalacion limpia del paquete no debe impedir reconstruir el estado del catalogo.

Si existen snapshots en:

- local;
- GitHub;
- Drive;

el wizard debe poder redescubrirlos durante la carga inicial y reconstruir el catalogo efectivo sin depender de estado previo de la instalacion.

## Tipos de snapshot

### OpenClaw global

Foto del estado global de OpenClaw fuera de los workspaces individuales.

Debe incluir manifiesto de composicion con:

- snapshot desplegado de cada agente en ese momento;
- configuracion global asociada;
- fecha y motivo.

### Agente no sensible

Workspace y material no sensible restaurable desde GitHub.

### Agente sensible

`agentDir`, `sessions`, variables necesarias y otros materiales cifrados.

### Agente completo

Combinacion logica de no sensible + sensible para restauracion total.

## Flujo principal del wizard

## Menu raiz

Al ejecutar `custodio wizard`, mostrar:

1. Ver estado general
2. Configuracion
3. Backups
4. Restauraciones y versiones
5. Catalogo e inspeccion
6. Ayuda
7. Salir

## 1. Ver estado general

Debe mostrar:

- GitHub configurado si/no
- Drive configurado si/no
- cifrado configurado si/no
- frecuencia actual
- retencion actual
- ultimo backup exitoso global
- ultimo backup exitoso por agente
- estado actual vivo y version desplegada de OpenClaw global
- resumen de estado actual, ultimo backup y ultima version restaurable por agente

## 2. Configuracion

Submenu:

1. Configurar/Reconfigurar GitHub
2. Configurar/Reconfigurar Drive
3. Configurar/Reconfigurar passphrase de cifrado
4. Configurar retencion
5. Configurar frecuencia
6. Configurar inclusiones/exclusiones no sensibles
7. Volver

Estas opciones deben estar siempre visibles y accesibles, incluso si GitHub o Drive ya estan funcionando.

Motivo:

- Victor puede querer cambiar repo, cuenta, token, remote, destino, passphrase, retencion o frecuencia en cualquier momento.

### GitHub

Debe permitir:

- ver repositorio actual autorizado;
- validar acceso;
- reemplazar repo/token;
- cambiar de cuenta o de repositorio autorizado;
- mantener historial previo sin borrar snapshots existentes.

La capa no sensible publicada a GitHub debe construirse con una allowlist real de estado fuente y operativo no sensible.

No debe incluir por defecto:

- dependencias reconstruibles;
- caches;
- mirrors;
- staging;
- snapshots locales;
- bundles cifrados;
- artefactos temporales.

Puede incluir artefactos instalables aprobados cuando formen parte explicita del plan de recuperacion y no comprometan sensibilidad.

### Drive

Debe permitir:

- mostrar estado del token actual;
- guiar el flujo headless;
- validar acceso al remote;
- reemplazar token o destino;
- cambiar de cuenta o de destino remoto;
- mantener snapshots existentes.

### Passphrase

Debe permitir:

- verificar presencia;
- advertir impacto de rotacion;
- cambiarla con confirmacion explicita.

## Estados de integracion

Cada integracion critica debe tener estado visible:

- `no configurado`
- `configurado pero no validado`
- `configurado y validado`
- `configurado pero con error`
- `pendiente de reintento`

Aplica al menos a:

- GitHub
- Drive
- cifrado/passphrase

## Politica de habilitacion y deshabilitacion del wizard

El wizard debe:

- deshabilitar solo lo estrictamente imposible;
- permitir lo parcialmente posible;
- mostrar siempre por que una opcion esta deshabilitada;
- ofrecer salto directo a la configuracion necesaria.

### Ejemplos de comportamiento

- si GitHub no esta configurado o validado:
  - deshabilitar acciones que dependan de GitHub;
  - mostrar mensaje explicito;
  - ofrecer `Configurar/Reconfigurar GitHub`.

- si Drive no esta configurado o validado:
  - deshabilitar acciones sensibles remotas imposibles;
  - mostrar mensaje explicito;
  - ofrecer `Configurar/Reconfigurar Drive`.

- si falta passphrase:
  - deshabilitar toda operacion sensible cifrada;
  - ofrecer `Configurar/Reconfigurar passphrase`.

- si una operacion puede continuar parcialmente:
  - permitirla;
  - marcar resultado como `incompleto` o `pendiente`.

### Retencion

Debe usar la politica de retencion por capa definida mas abajo en este documento.

La retencion no puede borrar inmediatamente snapshots por un simple cambio de configuracion; debe aplicarse en el siguiente ciclo de limpieza controlada.

### Frecuencia

Debe usar la politica de frecuencia definida mas abajo en este documento.

Tambien debe permitir decidir si:

- `backup openclaw` y `backup general` se ejecutan como flujo unico;
- o como dos jobs coordinados.

## 3. Backups

Submenu:

1. Ejecutar backup snapshot OpenClaw
2. Ejecutar backup general completo
3. Ejecutar backup de un agente
4. Ejecutar backup no sensible
5. Ejecutar backup sensible
6. Ver ultimos backups
7. Volver

### Backup snapshot OpenClaw

Debe:

- generar snapshot global;
- registrar manifiesto de composicion;
- marcarlo como historico;
- opcionalmente permitir marcarlo como referencia estable global.

Relacion con los otros flujos visibles:

- es el equivalente visible de `backup openclaw`;
- comparte la misma logica sensible global usada tambien por `backup sensitive openclaw`;
- no prueba GitHub, porque su destino remoto normal es Drive.

### Backup general completo

Debe:

- ejecutar snapshot no sensible de todos los agentes;
- publicar no sensible a GitHub;
- generar capa sensible cifrada para todos los agentes;
- generar snapshot global de OpenClaw;
- empujar a Drive cuando este disponible;
- registrar un manifiesto maestro del ciclo.

Si Drive o cifrado no estan disponibles:

- si falta Drive pero hay passphrase:
  - permitir backup sensible local;
  - dejar solo la subida remota sensible como `pendiente`;
- si falta passphrase:
  - deshabilitar toda la capa sensible;
  - permitir la parte no sensible;
- reflejar el resultado real en estado y reportes.

La parte no sensible publicada a GitHub debe representar fuente y estado no sensible recuperable, no una copia indiscriminada del workspace con artefactos derivados.

### Backup por agente

Debe permitir:

- solo no sensible;
- solo sensible;
- completo.

### Alineacion de flujos de backup visibles

Los cinco items visibles del submenu `Backups` deben permanecer alineados con el motor:

1. `Ejecutar backup snapshot OpenClaw` -> `backup openclaw`
2. `Ejecutar backup general completo` -> `backup general`
3. `Ejecutar backup de un agente` -> `backup agent <agent_id>`
4. `Ejecutar backup no sensible` -> `backup nonsensitive <agent_id>`
5. `Ejecutar backup sensible` -> `backup sensitive <agent_id>`

Regla de auditoria:

- la parte no sensible de `backup general`, `backup de un agente` y `backup no sensible` debe derivar de la misma politica base;
- la parte sensible de `backup general`, `backup de un agente` y `backup sensible` debe derivar de la misma politica base;
- `backup snapshot OpenClaw` debe auditarse como capa global sensible separada.

## 4. Restauraciones y versiones

Submenu:

1. OpenClaw global
2. Un agente
3. Volver

### 4.1 OpenClaw global

Opciones:

1. Ver versiones disponibles
2. Desplegar una version para prueba
3. Confirmar la desplegada como referencia estable
4. Volver al estado actual vivo previo
5. Volver a una version especifica
6. Ver manifiesto de una version
7. Volver

### 4.2 Un agente

Primero se elige `agentId`, luego:

1. Ver versiones disponibles
2. Desplegar una version para prueba
3. Confirmar la desplegada como referencia estable
4. Volver al estado actual vivo previo
5. Volver a una version especifica
6. Restaurar solo no sensible
7. Restaurar completo
8. Ver detalles/manifiesto
9. Volver

Si una restauracion completa no puede ejecutarse por falta de Drive o passphrase:

- la opcion debe quedar deshabilitada o advertida segun corresponda;
- la restauracion no sensible debe seguir disponible si es viable.

## Reglas de navegacion entre versiones

### Regla 1

`desplegar para prueba` cambia solo la version desplegada.

No cambia por si mismo el ultimo snapshot ni el estado actual vivo de referencia.

### Regla 2

Antes de cualquier despliegue sobre el sistema vivo:

- crear `resguardo automatico pre-cambio`;
- registrar de que estado se salio.

### Regla 3

`confirmar como referencia estable`:

- marca la version desplegada como nueva version confirmada del ambito;
- conserva la confirmada anterior como historica.

### Regla 4

`volver al estado actual vivo previo`:

- redespliega el resguardo correspondiente al estado vivo previo al inicio de la prueba;
- no borra las versiones probadas.

### Regla 5

`volver a una version especifica`:

- despliega cualquier version del catalogo;
- no la vuelve confirmada automaticamente.

### Regla 6

El estado desde el que se inicio la prueba debe seguir estando disponible.

Si ya existia como snapshot catalogado, no hace falta duplicarlo en el catalogo principal.

Si no existia o cambio desde el ultimo snapshot conocido, se crea `resguardo automatico pre-cambio`.

### Regla 7

El ultimo backup no redefine por si solo el estado actual vivo.

Si el usuario sigue trabajando despues del backup:

- el estado actual vivo puede ser mas nuevo que el ultimo snapshot;
- antes de desplegar otra version debe preservarse ese estado si no esta ya respaldado o referenciado de forma suficiente.

## Regla de consistencia para no duplicar inutilmente

No crear un nuevo snapshot catalogado como version principal si:

- el estado actual ya coincide con un snapshot identificado y recuperable.

Si el estado actual no coincide con uno recuperable o no tiene trazabilidad suficiente:

- crear un `resguardo automatico pre-cambio`.

Este resguardo:

- sirve para revertir;
- no reemplaza el catalogo principal de versiones;
- se conserva por defecto como salvaguarda local y no como publicacion remota normal;
- puede ocultarse por defecto de la navegacion normal, salvo modo avanzado o seccion de salvaguardas.

## Como se ve una lista de versiones

Cada entrada debe mostrar algo como:

- `estado vivo actual`
- `ultimo backup: 2026-07-16 00:00 UTC`
- `ultima version restaurable completa: 2026-07-16 00:00 UTC`
- `2026-07-15 09:00 UTC`
- `2026-07-14 22:00 UTC`

Si existe una version en prueba:

- `2026-07-15 09:00 UTC` `actualmente desplegada para prueba`

Si existe una version confirmada:

- debe verse marcada como `confirmada`.

## 5. Catalogo e inspeccion

Submenu:

1. Ver catalogo global
2. Ver catalogo por agente
3. Ver salvaguardas pre-cambio
4. Ver ultimos errores
5. Exportar resumen
6. Volver

## 6. Ayuda

Debe incluir:

- explicacion de GitHub vs Drive;
- explicacion de estado actual vivo vs ultimo backup vs ultima version restaurable;
- explicacion de resguardo automatico pre-cambio;
- aclaracion de que `prechange` es salvaguarda local de rollback y no backup remoto normal;
- comandos utiles;
- ubicacion de documentacion local;
- advertencias de seguridad.

## Politica de reconfiguracion

Se puede reconfigurar:

- repo GitHub;
- token GitHub;
- remote/token de Drive;
- passphrase;
- retencion;
- frecuencia;
- reglas de inclusion/exclusion.

Las reglas de inclusion/exclusion no sensibles deben entenderse como control de allowlist operativa para GitHub, no como permiso para arrastrar caches o dependencias reconstruibles.

La reconfiguracion:

- no borra snapshots existentes automaticamente;
- no invalida historiales previos por defecto;
- debe registrar desde cuando rige la nueva configuracion;
- debe advertir si una rotacion puede volver incompatibles restauraciones antiguas.

## Politica de retencion

Valores iniciales aprobados:

- copia local sensible: `10 dias`
- copia local no sensible: `10 dias`
- copia Drive sensible: `todas`
- copia GitHub no sensible: `todas`

Todos son configurables de forma independiente.

Reglas:

- conservar como minimo el periodo configurado;
- si hubo multiples snapshots en un mismo dia, conservar los del periodo;
- la limpieza debe ser tarea separada, no efecto lateral de navegar versiones;
- las versiones marcadas como `confirmada` no deben eliminarse sin confirmacion explicita o politica especial futura.

## Auditoria de `prechange`

La salvaguarda `prechange` debe auditarse aparte y no mezclarse con la prueba de backups normales.

Reglas de auditoria:

- debe activarse desde un flujo de restauracion, despliegue o retorno que preserve el estado vivo previo;
- debe crear `snapshot_id` con sufijo `_prechange`;
- debe quedar catalogada como salvaguarda local;
- no debe publicarse automaticamente a GitHub;
- no debe publicarse automaticamente a Drive.

## Politica de frecuencia

Valor inicial:

- `1 vez por dia`

Hora inicial:

- `00:00`

Zona horaria por defecto:

- `UTC`

La zona horaria debe pedirse y quedar configurable.

Valor previsto para Victor:

- `America/Argentina/Buenos_Aires`

Debe poder cambiarse a:

- otra frecuencia;
- ejecucion manual;
- coordinacion con cron/heartbeat.

## Politica del job automatico diario

Orden aprobado:

1. ejecutar `backup snapshot OpenClaw`
2. ejecutar `backup general completo`

Si alguna subida a GitHub o Drive falla:

- el item debe quedar marcado como `pendiente de subida`;
- debe reintentarse automaticamente en el siguiente ciclo diario;
- el wizard debe mostrar aviso y estado visible de pendientes.

## Ayuda y `--help`

Debe existir:

- `custodio --help`
- `custodio wizard --help`
- ayuda contextual en cada menu principal

Los comandos internos, si existen, deben documentarse como interfaz tecnica, no como interfaz principal.

## Relacion con la implementacion actual

La implementacion actual en `bin/custodio-engine` es un prototipo tecnico valido para:

- backup no sensible;
- backup sensible cifrado;
- push a GitHub;
- preparacion para Drive;
- restores tecnicos.

Pero no implementa aun:

- metadatos de estado actual vivo, ultimo backup, ultima version restaurable y version confirmada;
- version desplegada por ambito;
- navegacion real entre versiones;
- reconfiguracion integral guiada;
- politica operativa de retencion/frecuencia;
- `custodio wizard` como interfaz principal completa.

## Criterio de aprobacion para pasar a implementacion

Esta especificacion se considera lista para implementar si Victor aprueba:

1. `custodio wizard` como unica entrada principal;
2. modelo `estado actual vivo` vs `ultimo backup` vs `ultima version restaurable` vs `version confirmada`;
3. resguardo automatico pre-cambio solo cuando haga falta;
4. versionado independiente por agente y por OpenClaw global;
5. retencion y frecuencia reconfigurables con default de 10 dias locales, remoto en `todas`, 1 backup diario a las `00:00` y zona horaria configurable;
6. el backup no redefine por si solo el estado actual vivo;
7. reintento automatico de pendientes de GitHub/Drive en ciclos posteriores;
8. reconfiguracion sin borrado automatico de historiales;
9. snapshot global con manifiesto de composicion de agentes.

## Propuesta UX refinada

La propuesta UX refinada de `custodio wizard` queda aprobada como capa de interfaz sobre la arquitectura funcional de discovery, reconciliacion y sincronizacion incremental.

Su alcance es:

- eliminar `clear` automatico;
- breadcrumbs persistentes;
- menus con navegacion por flechas y opciones visibles de `Volver`, `Cancelar` y `Salir`;
- confirmaciones explicitas para acciones sensibles;
- reglas no sensibles con seleccion multiple clara;
- inclusiones y exclusiones mostradas en formato legible, idealmente en dos columnas si el ancho lo permite;
- jerarquia visual por colores y formato;
- origen visible de backups donde sea util, separado visualmente del estado:
  - estados: verde = correcto, ambar = pendiente/parcial, rojo = error/faltante/corrupto;
  - origenes: `L` azul, `G` violeta, `D` rosa/magenta.

### Integracion con la pantalla de carga

La propuesta UX refinada incluye la pantalla de carga inicial como parte del flujo visual del wizard.

Antes del menu principal, el usuario debe ver:

- progreso de discovery local;
- progreso de consulta GitHub;
- progreso de consulta Drive;
- progreso de reconciliacion;
- progreso de sincronizacion incremental;
- resultado final resumido antes de abrir el menu.

### Integracion con backups y catalogo

Los menus refinados deben apoyarse en el catalogo efectivo ya reconciliado y sincronizado.

Por eso:

- `Estado general` debe mostrar el estado efectivo real;
- `Restauraciones y versiones` debe actuar sobre versiones reales disponibles;
- `Catalogo e inspeccion` debe mostrar el inventario efectivo por ambito y por origen.
