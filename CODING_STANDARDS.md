# Convenciones de ldev

Cada convención con el fichero que la demuestra (lo lee la skill `code-review`). Lo que comprueban ESLint, Prettier y `tsc` no se repite aquí.

- **Capas con dependencias en un solo sentido** (`cli → commands → entrypoints → features → core`), impuestas con ESLint (`no-restricted-imports`, ADR 0004). Ejemplo: `eslint.config.js`
- **`commands/` es fino**: lee opciones, llama a un flujo de `features/` y pinta el resultado. Ejemplo: `src/commands/resource/`
- **Un solo cliente HTTP de Liferay** (`LiferayGateway`); nada de `fetch()` directo contra Liferay (ADR 0005). Ejemplo: `src/features/liferay/liferay-gateway.ts`
- **Errores de dominio con fábrica**: se lanza un `CliError` con código estable y mensaje sin secretos, nunca `throw new Error()` en una feature (ADR 0006). Ejemplo: `src/features/liferay/errors/liferay-error-factory.ts`
- **Contratos con Zod**: toda salida `--json` y toda respuesta del dashboard tiene su esquema, y el tipo sale de `z.infer<>` (ADR 0003). Ejemplo: `src/core/contracts/index.ts`
- **Importaciones con `ImportStrategy`**: `resolveLocal → findRemote → upsert → verify` (ADR 0007). Ejemplo: `src/features/liferay/resource/import-engine.ts`
- **ESM con especificadores `.js`** en las importaciones de TypeScript. Ejemplo: `src/index.ts`
- **El carril de test más estrecho que pruebe el comportamiento**: unit, integration, smoke o system. Ejemplo: `tests/unit/`, `tests/integration/`
