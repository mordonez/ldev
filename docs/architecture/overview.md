# Architecture and operating model

This document is the shared architecture and operating-model context for contributors and AI agents working on `ldev`. It is linked from `AGENTS.md`.
If this file conflicts with code, the code wins and this file should be updated.

## Product Shape

`ldev` is an operational CLI for Liferay maintenance work. It helps developers and agents:

- understand the current project and portal state
- diagnose local environment, runtime, OSGi, data, and content failures
- reproduce production-like issues in controlled local environments
- apply the smallest safe fix
- verify the result with structured evidence

The product is the operational loop: understand, diagnose, fix, verify. Agent workflows, JSON output, and bootstrap files are support layers on top of that loop, not a separate product story.

Non-goals:

- a generic Liferay CLI
- a plugin platform
- cross-stack tooling beyond Liferay maintenance
- replacing standard Liferay Workspace conventions
- speculative abstractions for hypothetical future adapters

## Domain Language

The domain vocabulary (Portal, Site, Page, Structure, Template, ADT, Fragment, OSGi bundle, and the `ldev` terms) lives in [`GLOSSARY.md`](https://github.com/mordonez/ldev/blob/main/GLOSSARY.md). Use those terms consistently in code, docs, tests, and architecture discussions.

## Canonical Resource Vocabulary

`ldev resource` uses resource-specific option names instead of generic aliases:

- Structure selectors use `--structure`.
- Template selectors use `--template`.
- ADT selectors use `--adt`.
- `adt --id` is only for the numeric ADT template id; it is not a general alias.
- Template creation uses `--structure` for the related structure key.

Examples:

```bash
ldev resource structure --site /global --structure BASIC
ldev resource template --site /global --template NEWS_TEMPLATE
ldev resource export-structure --site /global --structure BASIC
ldev resource export-template --site /global --template NEWS_TEMPLATE
ldev resource export-adt --site /global --adt SEARCH_RESULTS --widget-type search-result-summary
ldev resource import-structure --site /global --structure BASIC --check-only
ldev resource migration-init --site /global --structure BASIC
```

## Operating Model

Every command should fit one phase of the operational loop:

| Phase      | Purpose                                     | Representative commands                                                                                                          |
| ---------- | ------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------- |
| Understand | Resolve project, runtime, and portal state. | `ldev context`, `ldev status`, `ldev portal inventory ...`                                                                       |
| Diagnose   | Localize a failure.                         | `ldev doctor`, `ldev logs diagnose`, `ldev osgi diag <bundle>`                                                                   |
| Fix        | Apply the smallest safe local change.       | `ldev deploy module`, `ldev resource import-* --check-only`, then a deliberate mutation                                          |
| Verify     | Prove the result with fresh evidence.       | `ldev portal check`, `ldev portal inventory ... --json`, `ldev resource structure/template/adt`, `ldev logs diagnose --since 5m` |

Resource verification must be read-after-write. Do not treat log output as sufficient proof that a portal resource changed correctly.

## Architecture

The codebase is layered:

```text
src/
  cli/          CLI framework: context, helpers, output rendering, error normalization
  commands/     Commander registration and option mapping only (thin)
  entrypoints/  Long-lived server processes: dashboard (HTTP)
  features/     Reusable domain workflows and business logic (no process ownership)
  core/         Zero-dependency infrastructure: config, HTTP, output, contracts, platform, utils
  testing/      Test helpers only
```

Dependency direction:

```text
cli → commands → [entrypoints] → features → core
```

Rules (enforced by ESLint `no-restricted-imports`):

- `core/` must not import from `features/`, `commands/`, or `entrypoints/`.
- `features/` must not import from `entrypoints/`.
- `commands/` must not import from `features/` directly (only via entrypoint or through the command's feature call).
- `commands/` should stay thin: parse options, call one feature workflow, render the result.
- `entrypoints/` aggregate features into a running surface; they never own business logic.
- Feature modules should accept dependencies as parameters where tests need fakes.
- Shared behavior belongs in `core/` only when it is genuinely cross-domain.

See [ADR 0001–0004](../adr/0001-monorepo-vs-single-package.md) for the rationale behind this layout.

## Architectural Patterns

### LiferayGateway — single typed HTTP client for all Liferay API calls

`src/features/liferay/liferay-gateway.ts`. All features call `gateway.getJson<T>()`, `postJson<T>()`, etc. The gateway owns OAuth token caching (honouring `expires_in`), a forced-refresh retry on 401, and error conversion: non-2xx responses become `LIFERAY_GATEWAY_ERROR` with `details: {status, path}`. Branch on them with `isGatewayStatus(error, 404)` / `getGatewayStatus(error)`, never by matching message text. No direct `fetch()` calls against authenticated Liferay endpoints anywhere else. See [ADR 0005](../adr/0005-liferay-gateway.md).

### Domain error factories — typed, coded, secret-sanitized throws

Each domain has exactly one factory: `LiferayErrors`, `EnvErrors`, `DeployErrors`, `WorktreeErrors`, `OAuthErrors`, `DbErrors`. Every factory method returns a `CliError` with a stable `.code` (e.g., `LIFERAY_SITE_NOT_FOUND`) and a message scrubbed of secrets via `src/core/errors-sanitize.ts`. `throw new Error()` inside a feature is a code-review rejection. See [ADR 0006](../adr/0006-domain-error-factories.md).

### ImportEngine/ImportStrategy — typed lifecycle for Liferay resource import

`src/features/liferay/resource/import-engine.ts`. All resource sync operations (structures, templates, ADTs, fragments) implement `ImportStrategy<Local, Remote>` with four required steps: `resolveLocal → findRemote → upsert → verify`. The engine runs the loop and handles progress/errors. See [ADR 0007](../adr/0007-sync-engine-strategy.md).

### Zod contracts — source of truth for structured CLI output and dashboard routes

`src/core/contracts/`. All `--json` CLI outputs and dashboard API responses have explicit Zod schemas. TypeScript types are derived from schemas with `z.infer<>`. Import from `src/core/contracts/index.ts`. See [ADR 0003](../adr/0003-zod-contracts-in-core.md).

## Important Modules

- `src/cli/command-helpers.ts`: formatted command actions and output rendering.
- `src/cli/command-context.ts`: command-time config, printer, cwd, and project context.
- `src/core/config/schema.ts`: `AppConfig` type — the single config object passed to all features.
- `src/core/config/project-context.ts`: detected repo, project type, profiles, env, inventory, and config.
- `src/core/contracts/index.ts`: all Zod schemas for structured CLI output and dashboard routes.
- `src/features/liferay/liferay-gateway.ts`: typed HTTP client for all Liferay API calls.
- `src/features/liferay/errors/liferay-error-factory.ts`: `LiferayErrors` factory (template for other factories).
- `src/features/liferay/resource/import-engine.ts`: `ImportEngine` + `ImportStrategy` interfaces.
- `src/features/liferay/`: portal, inventory, resource, page layout, auth, and Liferay-specific operations.
- `src/commands/resource/`: resource command registration split by workflow group.
- `src/entrypoints/dashboard/`: HTTP server, route handlers, Preact client.
- `src/features/agent/`: `ldev ai bootstrap` — runtime agent context generation.
- `templates/ai/`: skills and project templates; `docs/ai/` for copy-paste agent meta-files.

## ADR Index

Architecture Decision Records in `docs/adr/`. Read before changing the patterns above.

| ADR | Decision |
|---|---|
| [0001](../adr/0001-monorepo-vs-single-package.md) | Stay single-package; use directories + lint instead of `packages/` |
| [0002](../adr/0002-entrypoints-layer.md) | Introduce `entrypoints/` for long-lived server processes |
| [0003](../adr/0003-zod-contracts-in-core.md) | Zod schemas in `core/contracts/` as contract source of truth |
| [0004](../adr/0004-eslint-boundary-enforcement.md) | ESLint `no-restricted-imports` to enforce layer boundaries |
| [0005](../adr/0005-liferay-gateway.md) | LiferayGateway as the single Liferay HTTP abstraction |
| [0006](../adr/0006-domain-error-factories.md) | Domain error factories: typed, coded, secret-sanitized |
| [0007](../adr/0007-sync-engine-strategy.md) | ImportEngine/ImportStrategy for resource sync |
| [0008](../adr/0008-remove-mcp-server.md) | Remove ldev MCP server; cli+skills is the agent integration path |
| [0009](../adr/0009-remove-ai-install.md) | Remove `ldev ai install`; skills delivered via copy-paste or `npx skills add` |
| [0010](../adr/0010-adoptar-el-estandar.md) | Adopt the Obrador Standard (just, mise, lefthook); keep ESLint and Prettier |

## Output And Error Contracts

Automation should consume structured output:

- `--json` emits one JSON value.
- `--ndjson` emits one JSON value per line for streaming-capable workflows.
- `--strict` wraps success as `{ "ok": true, "data": ... }`.

All errors should flow through CLI error normalization (`src/cli/errors.ts`). Domain error factories provide stable error codes; messages must be safe to display and must not leak secrets. Commander usage failures become `CLI_USAGE_ERROR` (exit code 2) and, in `--json`/`--ndjson` mode, use the same `{ok: false, error}` envelope on stderr as every other failure. Code that maps errors to behaviour (HTTP status in the dashboard, retry or skip decisions) must branch on `error.code` or `error.details`, not on message text.

## Configuration Model

- `.liferay-cli.yml`: versioned, non-secret defaults.
- `.liferay-cli.local.yml`: local non-versioned overrides where applicable.
- `docker/.env`: Docker runtime environment for local Compose projects.
- Environment variables: preferred source for credentials.
- `--repo-root` and `REPO_ROOT`: run against another checkout root without changing directory.
- `ldev portal` and `ldev resource` support Liferay connection overrides for URL, OAuth client id, client secret env var, scope aliases, and timeout.

Do not put plaintext OAuth secrets or passwords in versioned project files.

### Remote portal (no local repo)

`ldev` can operate against a remote Liferay instance without a local project repository. Set the three required environment variables and run from any directory:

```bash
export LIFERAY_CLI_URL=https://remote.portal.com
export LIFERAY_CLI_OAUTH2_CLIENT_ID=<client-id>
export LIFERAY_CLI_OAUTH2_CLIENT_SECRET=<client-secret>

ldev portal inventory sites
ldev portal inventory structures --site /global
ldev resource structure --site /global --structure BASIC
ldev resource template --site /global --template NEWS_TEMPLATE
ldev resource adt --site /global --adt SEARCH_RESULTS --widget-type search-result-summary
```

For resource commands that read from or write to local files (export, import, sync), pass an absolute path with `--file` or `--dir`. When no `--file` is given, relative paths are resolved against `cwd` instead of a repo root:

```bash
ldev resource export-structure --site /global --structure BASIC --file /tmp/BASIC.json
ldev resource import-structure --site /global --structure BASIC --file /tmp/BASIC.json
```

## Safety Invariants

- Always discover the target project and portal before mutating state.
- Always use `--json` for automation.
- Always run `--check-only` before resource mutations when the command supports it.
- Do not use plural resource mutation commands without explicit human approval.
- Prefer focused commands over broad deploys or broad imports.
- Diagnose failed commands before retrying.
- Verify mutations with operation-specific evidence.

## Testing Lanes

- **Unit**: `tests/unit`, fast pure logic or dependency-injected fakes.
- **Integration**: `tests/integration`, CLI behavior against temp repos without Docker.
- **Smoke**: `tests/smoke`, end-to-end behavior against a real local runtime.
- **System**: `tests/system`, high-I/O package and installed-CLI verification.

Use the narrowest lane that can prove the behavior. Real Docker lifecycle belongs in smoke tests. Installed package checks belong in system tests.

## Release And Packaging

- Package name: `@mordonezdev/ldev`.
- CLI binary: `ldev`.
- Runtime: Node `>=22`.
- Module format: ESM, with `.js` import specifiers in TypeScript source.
- Build: `tsdown`.
- Release management: `release-please` and Conventional Commits.
- Published files include `dist/`, selected `templates/`, docs/readme/license metadata, and packaged AI assets.

## Reading Order

For new contributors and agents:

1. `README.md` — product story.
2. `GLOSSARY.md` and this document — domain language, architecture, and key patterns.
3. `CONTRIBUTING.md` — workflow, conventions, architectural principles, and test taxonomy.
4. `docs/adr/` — rationale behind the key structural decisions.
5. [`layers.md`](./layers.md) — formal layer model with full rules.
6. [`contracts.md`](./contracts.md) — how to write and evolve contract schemas.
7. `src/cli/command-groups.ts` — namespace registration for the CLI.
8. The relevant `src/commands/<domain>/` and `src/features/<domain>/` pair for the area you are working in.
