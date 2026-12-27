# 0010. Adoptar el Estándar

- Estado: aceptada
- Fecha: la del commit que la añade

## Contexto

Cada Proyecto de Miguel tenía sus propios comandos, hooks, CI y documentos, y cambiar de uno a otro costaba pensar.

## Decisión

ldev sigue el Estándar (`mordonez/obrador-estandar`): las siete Recetas de `just`, versiones en `mise.toml`,
hooks con lefthook, CI en línea (`ci.yml` conserva los jobs propios y el job `check` ejecuta `just check`), Dependabot, gitleaks y osv-scanner, `.env.example` solo con
nombres y `AGENTS.md` con las secciones fijas. Se aplica con Copier y se
actualiza con `copier update`.

## Consecuencias

- ESLint y Prettier se conservan en lugar de Biome (Excepción `biome`: ESLint aplica las fronteras entre módulos del ADR 0004).
- Lo que este Proyecto no cumpla a propósito va como Excepción al Estándar, con su motivo, en `AGENTS.md`.
- Un cambio del Estándar llega como Actualización al Estándar (`copier update`), que integra Miguel.
