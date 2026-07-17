# Manual de Uso de Custodio Wizard

## Objetivo

Este manual explica:

- que guarda cada tipo de backup;
- para que casos sirve cada uno;
- que cobertura real de restauracion ofrece;
- cuando alcanza con `no sensible`;
- cuando hace falta tambien `sensible`;
- cuando hace falta sumar `OpenClaw global`.

## Regla mental simple

Pensalo en tres capas:

- `OpenClaw global`
  - guarda el estado global sensible de OpenClaw;
  - incluye credenciales, pairing, identidad del dispositivo, base global y otros artefactos operativos globales.

- `Agente no sensible`
  - guarda el workspace del agente;
  - incluye codigo, scripts, docs, skills, prompts, memoria de workspace y configuracion no sensible.

- `Agente sensible`
  - guarda el estado operativo sensible del agente;
  - incluye sus bases del `agentDir`, estado interno de Codex, goals, memories, configuracion operativa y export de entorno.

Para recuperar un agente completo como estaba, normalmente necesitas:

- `no sensible del agente`
- `sensible del agente`

Y si ademas se perdio o cambio algo global de OpenClaw:

- `OpenClaw global`

## Que guarda cada backup

### 1. Backup snapshot OpenClaw

Comando o menu:

- `Ejecutar backup snapshot OpenClaw`

Guarda:

- `credentials/`
- `devices/`
- `identity/`
- `logs/`
- `media/`
- `plugin-skills/`
- `skill-workshop/`
- `state/openclaw.sqlite`
- `workspace-attestations/`
- `openclaw.json*`

No guarda:

- workspaces de agentes;
- codigo del agente;
- WAL y SHM de `state/openclaw.sqlite`.

Sirve para:

- recuperar pairing, credenciales o estado global de OpenClaw;
- reinstalar OpenClaw y volver a dejar operativo el plano global;
- recuperar Telegram, dispositivos pareados y configuracion global si eso se rompio.

No alcanza para:

- reconstruir por si solo un agente completo;
- recuperar skills o codigo del workspace de un agente.

### 2. Backup general completo

Comando o menu:

- `Ejecutar backup general completo`

Guarda:

- no sensible de todos los agentes;
- sensible de todos los agentes;
- OpenClaw global sensible.

Publica:

- GitHub: la parte no sensible;
- Drive: la parte sensible y OpenClaw global;
- local: todas las capas.

Sirve para:

- desastre total;
- reinstalacion desde cero;
- tener una fotografia completa del sistema;
- recuperar OpenClaw y todos los agentes en conjunto.

Es el modo recomendado cuando:

- queres una cobertura amplia;
- hubo muchos cambios;
- queres un punto de restauracion serio antes de tocar varias cosas.

### 3. Backup de un agente

Comando o menu:

- `Ejecutar backup de un agente`

Guarda:

- no sensible del agente;
- sensible del agente.

Publica:

- GitHub: no sensible del agente;
- Drive: sensible del agente;
- local: ambas capas.

Sirve para:

- congelar el estado completo de un agente puntual;
- volver a un agente como estaba, sin tocar a los demas;
- proteger cambios grandes sobre skills, prompts, configuracion o estado interno del agente.

Es el modo recomendado cuando:

- solo te preocupa un agente;
- vas a tocar ese agente fuerte;
- queres rollback completo de ese agente.

### 4. Backup no sensible

Comando o menu:

- `Ejecutar backup no sensible`

Guarda:

- solo el workspace del agente.

Incluye tipicamente:

- `AGENTS.md`, `SOUL.md`, `TOOLS.md`, `USER.md`, `CONFIG_INICIAL.md`;
- `bin/`, `docs/`, `skills/`, `memory/`, `exports/`, `installer/`, `templates/`, `assets/`, `references/`, `prompts/`;
- otros archivos no sensibles aprobados por allowlist.

No incluye:

- bases SQLite del agente;
- secretos;
- env exportado;
- estado interno vivo del agente;
- credenciales globales de OpenClaw.

Sirve para:

- recuperar codigo, docs, prompts, skills y memoria del workspace;
- revertir una skill o un cambio documental;
- volver al contenido visible del workspace sin traer estado sensible.

No alcanza cuando:

- queres recuperar goals, memories o estado interno del agente;
- queres restaurar un agente operativo exactamente como estaba;
- necesitas Telegram, pairing o credenciales.

### 5. Backup sensible

Comando o menu:

- `Ejecutar backup sensible`

Guarda:

- `openclaw-agent.sqlite`
- `codex-home/state_5.sqlite`
- `codex-home/goals_1.sqlite`
- `codex-home/memories_1.sqlite`
- `config.toml`
- `installation_id`
- `skills` del runtime del agente
- `sessions/sessions.json`
- bundle `runtime-env`

Excluye lo pesado y reconstruible:

- `.tmp`
- `cache`
- `tmp`
- `shell_snapshots`
- `codex-home/sessions`
- `logs_2.sqlite`
- `*.sqlite-wal`
- `*.sqlite-shm`
- historiales `jsonl`, `trajectory`, `reset`, `skills-prompts`

Sirve para:

- recuperar el estado operativo sensible del agente;
- restaurar bases internas, goals y memories;
- conservar configuracion viva que no esta en el workspace.

No alcanza por si solo para:

- restaurar el workspace no sensible del agente;
- recuperar Telegram global o pairing de OpenClaw;
- reconstruir completamente un agente si tambien perdiste su workspace.

## Casos de uso reales

### Caso A. Perdi todo e instale OpenClaw desde cero

Necesitas:

- `backup snapshot OpenClaw` mas reciente util;
- `backup general completo` mas reciente util;
- o, como minimo, `OpenClaw global` + `backup de un agente` para cada agente que quieras recuperar.

Cobertura:

- `OpenClaw global` te devuelve el plano global sensible;
- `no sensible` desde GitHub te devuelve el workspace;
- `sensible` desde Drive o local te devuelve el estado operativo del agente.

Recomendacion:

- para desastre total, el mejor punto de partida es siempre `backup general completo`.

### Caso B. Quiero recuperar solo un agente, los demas estan bien

Necesitas:

- `backup de un agente`

O bien:

- `backup no sensible` del agente;
- `backup sensible` del agente.

Si ademas se rompio Telegram o algo global:

- sumar `backup snapshot OpenClaw`.

### Caso C. Cambie una skill ayer y no me gusto como quedo

Si el cambio fue solo en:

- `skills/`
- `docs/`
- `prompts/`
- scripts del workspace

Entonces normalmente alcanza con:

- `backup no sensible`

Si el cambio tambien arrastro estado operativo:

- goals;
- memories;
- configuracion sensible;
- estado interno de Codex;

Entonces conviene:

- `backup de un agente`

### Caso D. Quiero recuperar el agente como estaba ayer, no solo el codigo

Necesitas:

- `backup de un agente`

Porque solo `no sensible` te devuelve el workspace, pero no el estado interno del agente.

### Caso E. Se rompio Telegram o la integracion global

Necesitas:

- `backup snapshot OpenClaw`

Punto importante:

- Telegram, pairing y credenciales globales viven en la capa global sensible;
- no alcanza con `backup no sensible`;
- y normalmente tampoco alcanza con `backup sensible` de un agente aislado.

### Caso F. Quiero un rollback serio antes de tocar varias cosas

Usa:

- `backup general completo`

Es la mejor cobertura cuando queres preservar todo el estado operativo antes de un cambio amplio.

## Cobertura real por tipo

| Tipo | Recupera workspace | Recupera estado del agente | Recupera estado global OpenClaw | Recupera Telegram/global creds |
| --- | --- | --- | --- | --- |
| `backup snapshot OpenClaw` | no | no | si | si |
| `backup no sensible` | si | no | no | no |
| `backup sensible` | no | si | no | no |
| `backup de un agente` | si | si | no | no |
| `backup general completo` | si | si | si | si |

## Como elegir rapido

Usa `backup general completo` si:

- queres maxima cobertura;
- vas a tocar varias cosas;
- queres estar cubierto ante desastre total.

Usa `backup de un agente` si:

- el riesgo esta concentrado en un agente;
- queres rollback completo de ese agente.

Usa `backup no sensible` si:

- solo te importa codigo, skills, docs o prompts.

Usa `backup sensible` si:

- solo queres preservar el estado interno sensible del agente;
- ya sabes que el workspace no sensible esta bien o ya esta respaldado.

Usa `backup snapshot OpenClaw` si:

- queres proteger el plano global;
- estas tocando integraciones, pairing, identidad o credenciales globales.

## Sobre `prechange`

`prechange` no es un backup normal de publicacion.

Es:

- una salvaguarda local de rollback;
- generada por flujos de restauracion o retorno;
- pensada para volver atras del estado vivo previo.

No debe usarse como prueba principal de publicacion a GitHub o Drive.

## Recomendacion operativa

Secuencia recomendada antes de cambios importantes:

1. `backup snapshot OpenClaw`
2. `backup general completo`

Secuencia recomendada antes de tocar solo un agente:

1. `backup de un agente`

Secuencia recomendada antes de tocar solo una skill o documentacion:

1. `backup no sensible`

## Uso conversacional esperado de Custodio

Si Victor lo pide en lenguaje natural, Custodio debe preferir operar mediante su motor y wizard, no mediante trabajo manual fuera de flujo.

Ejemplos de pedidos validos:

- `hace un backup general`
- `hace un backup de custodio`
- `purga Drive`
- `mostrame el estado`
- `restaura el backup de ayer de forjador`

La expectativa operativa correcta es:

- ejecutar el flujo de Custodio correspondiente;
- esperar a que termine;
- verificar el resultado;
- devolver un resumen claro del resultado real.
