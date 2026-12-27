# ldev

## Qué es

CLI de npm (`@mordonezdev/ldev`) para flujos de desarrollo y mantenimiento avanzados con entornos locales de Liferay: entender, diagnosticar, arreglar y verificar. No tiene servicio ni app desplegada.
Sigue el Estándar de Miguel Ordóñez (`mordonez/obrador-estandar`, versión en `.copier-answers.yml`).

## Comandos

Todo pasa por `just` (`just --list`): `setup`, `dev`, `fix`, `check`, `e2e`, `verify`, `deploy`. Son un adaptador fino sobre los scripts de `package.json`, que siguen siendo la fuente.

- `just setup`: `npm ci` (el `prepare` hace `build`), herramientas de `mise.toml` y hooks de lefthook.
- `just check` (= `npm run check`): lint, formato, tipos, tests y build. Antes de dar un trabajo por terminado.
- `just fix`: `npm run lint:fix` y `npm run format`.
- `just verify` (= `npm run verify:ci` + gitleaks y osv-scanner): antes de subir.
- `just dev`, `just e2e`, `just deploy`: no aplican (CLI sin servicio); salen con 0.
- Docs: `npm run verify:docs` (build de VitePress y enlaces). Smoke y system: `npm run test:smoke`, `npm run test:system`.

## Dónde está cada cosa

- `GLOSSARY.md`: términos del dominio; úsalos tal cual.
- `CODING_STANDARDS.md`: convenciones, cada una con el fichero que la demuestra.
- `docs/architecture/overview.md`: arquitectura, modos de operación, invariantes de seguridad y carriles de test. Léelo antes de tocar `src/`.
- `docs/architecture/layers.md` y `contracts.md`: reglas de capas y contratos.
- `docs/adr/`: decisiones. `docs/specs/`: Especificaciones y Criterios (los escribe Obrador).
- `CONTRIBUTING.md`: flujo de contribución y taxonomía de tests. `skills/` y `templates/` son el producto: no son documentación del repo.

## Reglas que no se doblan

- Nunca hagas commit directo a `main`: antes de commitear, comprueba que no estás en `main` (si lo estás, crea o cambia a una rama de feature, fix o mantenimiento). Todo llega a `main` por un PR revisado.
- Títulos de PR: en estilo conventional commit, sin prefijos como `[CODEX]`.
- Commits con conventional commits (`tipo(ámbito): descripción`): lo comprueba el hook `commit-msg` y los lee release-please para versionar.
- Test primero: todo cambio de comportamiento llega con el test que falla sin él.
- Las capas (`cli → commands → entrypoints → features → core`) las impone ESLint; no las saltes.
- Ante un Portal real: descubre antes de mutar, usa `--json` y `--check-only`, y no uses mutaciones plurales sin aprobación humana.
- Desplegar es cosa de Miguel: `just deploy` no hace nada aquí.

## Despliegue y salud

No se despliega. Salud: no aplica.

Lo que sí hay es la publicación en npm: `release-please` abre la PR de versión a partir de los commits convencionales y, al fusionarla, `npm-publish.yml` publica `@mordonezdev/ldev`. No cambies ese circuito sin avisar a Miguel.

## Secretos

Solo nombres, en `.env.example` (variables operativas del CLI; sin valores). `ldev` no tiene secretos propios, así que `secretos.sops.yaml` está vacío pero cifrado, para cumplir el Estándar; los edita solo Miguel (`just secretos`). `just check` y `just verify` funcionan sin clave.

`NPM_TOKEN` es un secreto de GitHub Actions del repo, fuera de sops: solo lo usa `npm-publish.yml`. Ningún agente lo ve ni lo migra.

## Fuera de los agentes

- `.claude/` y el `core.hooksPath` de la copia de Miguel: los aplica él. Tras integrar, `git config --unset core.hooksPath && just setup`.
- La publicación en npm y los secretos de GitHub Actions.

## Excepciones al Estándar

- **biome**: se conservan ESLint (con fronteras entre módulos, ADR 0004) y Prettier. Motivo: sustituirlos por Biome cambiaría el lint y las reglas de capas.
- **ci**: `ci.yml` es propia del repo (CI en línea) y su job `check` ejecuta `just check`; conserva además integración, cobertura, audit y smoke. Motivo: hace más que `just check`.
- **verify**: `just verify` ejecuta `npm run verify:ci` en lugar de check + build + e2e. Motivo: ese script ya incluye build, integración y smoke y no hay e2e.
