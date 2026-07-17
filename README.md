# Custodio para OpenClaw Docker

Custodio es un paquete instalable para agregar backups, restauracion y auditoria de estado sobre una instalacion existente de OpenClaw dentro de Docker.

Este repositorio-paquete esta pensado para:

- clonar;
- instalar;
- usar `custodio wizard`.

No es un repo de desarrollo de Custodio.
No construye OpenClaw desde cero.
No reemplaza la instalacion base de OpenClaw.

## Requisitos

Este paquete esta diseñado para ejecutarse:

- dentro de un contenedor Docker;
- con una instalacion existente de OpenClaw;
- normalmente bajo `OPENCLAW_ROOT=/home/node/.openclaw`.

El instalador falla si:

- no estas dentro de un contenedor Docker;
- no existe una instalacion reconocible de OpenClaw;
- faltan dependencias basicas como `bash`, `tar`, `gzip`, `openssl` o `git`.

## Instalacion normal

Si ya estas dentro de un contenedor con OpenClaw operativo:

```bash
git clone <repo-publico-de-custodio>
cd <repo-publico-de-custodio>
./install.sh
custodio wizard
```

## Instalacion limpia

Para reinstalar Custodio limpiando su estado local:

```bash
./install.sh --clean-state
```

## Instalacion limpia con borrado remoto total

Para reinstalar Custodio y ademas borrar el contenido remoto de GitHub y Drive:

```bash
./install.sh --clean-state --purge-github --purge-drive
```

Este modo:

- limpia el estado local de Custodio;
- borra todo el contenido trackeado del repo remoto de GitHub configurado para Custodio;
- borra todo el contenido bajo el target remoto configurado de Drive, manteniendo la raiz del target.

## Doctor

`doctor.sh` es opcional.

Sirve para diagnosticar si el entorno parece apto antes de instalar:

```bash
./doctor.sh
```

No hace falta correrlo en el flujo normal si simplemente queres instalar.

## Actualizacion

Para actualizar el runtime de Custodio sin borrar estado local:

```bash
./upgrade.sh
```

## Comandos principales

Despues de instalar:

```bash
custodio wizard
custodio status
custodio drive
custodio drive-vars
custodio drive-check
```

## Que incluye este paquete

- instalador
- upgrade
- doctor
- runtime de Custodio
- wizard interactivo
- engine tecnico
- binario embebido de `rclone`
- documentacion de uso y recuperacion

## Documentacion incluida

- `MANUAL_USO_CUSTODIO_WIZARD.md`
- `DOCKER_ENV.md`
- `runtime/docs/PAQUETE_CUSTODIO.md`
- `runtime/docs/ESPECIFICACION_CUSTODIO_WIZARD.md`

## Licencia

Este paquete se distribuye bajo licencia `MIT`.

## Alcance

Custodio cubre:

- backup no sensible por agente;
- backup sensible por agente;
- backup global sensible de OpenClaw;
- publicacion no sensible a GitHub;
- publicacion sensible a Drive;
- restauraciones en staging o en vivo;
- resguardos locales de pre-cambio.

## Importante

Si queres publicar este paquete como repo publico, la recomendacion es subir **el contenido de este bundle** como raiz del repo publico instalable, no el workspace de desarrollo original.
