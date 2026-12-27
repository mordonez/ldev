# Recetas del Estándar (mordonez/obrador-estandar). `just --list` las enseña.
# Las siete (setup, dev, fix, check, e2e, verify, deploy) existen en todos los repos;
# la que no aplica lo dice y sale con 0.

set positional-arguments
set shell := ["mise", "exec", "--", "bash", "-euo", "pipefail", "-c"]
set script-interpreter := ["mise", "exec", "--", "bash", "-euo", "pipefail"]
export PATH := justfile_directory() + "/node_modules/.bin:" + env("PATH")

# Lista las recetas
_default:
    @just --list --unsorted

# Prepara el repo: herramientas (mise), dependencias y hooks de git
setup:
    #!/usr/bin/env bash
    set -euo pipefail
    mise trust --yes --quiet
    mise install --yes
    if [ -f package-lock.json ]; then mise exec -- npm ci; else mise exec -- npm install; fi
    # Hooks: solo en la raíz de un repo git y fuera del recinto de Obrador (allí .git/hooks no se escribe) y del dev
    # container (apuntarían a binarios de Linux que el anfitrión no tiene).
    if [ -n "${SANDBOX_RUNTIME:-}" ] || [ -n "${CI:-}" ] || [ -n "${DEVCONTAINER:-}" ]; then
      echo "hooks: no se instalan aquí (recinto, CI o dev container)"
    elif [ "$(git rev-parse --show-toplevel 2>/dev/null)" = "$PWD" ]; then
      # --reset-hooks-path quita un core.hooksPath heredado (.husky, .githooks): si no, git no ve los de lefthook.
      if [ -n "$(git config --local --get core.hooksPath || true)" ]; then git config --local --unset-all core.hooksPath; fi
      mise exec -- lefthook install --reset-hooks-path
      hooks="$(git rev-parse --path-format=absolute --git-path hooks)"
      for h in pre-commit commit-msg pre-push; do
        if ! grep -qs lefthook "$hooks/$h"; then
          echo "hooks: $hooks/$h no es de lefthook (¿core.hooksPath global?: git config --show-origin core.hooksPath)" >&2
          exit 1
        fi
      done
      echo "hooks: lefthook instalado en $hooks"
    else
      echo "hooks: no es la raíz de un repo git; no se instalan"
    fi

# Levanta la app en local: no aplica, ldev es un CLI sin servicio
dev:
    @echo "no aplica: ldev es un CLI, no tiene servicio que levantar"

# Formatea y aplica los arreglos automáticos
fix:
    npm run lint:fix
    npm run format

# La puerta rápida (npm run check): lint, formato, tipos, tests y build. Sin red ni secretos
check: _dependencias
    npm run check

# Si faltan dependencias o herramientas (p. ej., tras integrar un cambio que trae otras), lo dice en vez de
# «command not found»: el pre-push corre `just check` en la copia de Miguel.
[private]
[script]
_dependencias:
    if [ ! -d node_modules ] || ! npm ls --depth=0 >/dev/null 2>&1; then
      echo "Faltan dependencias de npm o no son las de package.json: ejecuta \`just setup\`." >&2
      exit 1
    fi

# Tests de punta a punta contra la app local
e2e:
    @echo "no aplica: ldev no tiene servicio; los tests de humo van en npm run test:smoke"

# check + build + e2e + escaneo de secretos y de dependencias. La CI hace lo mismo sin e2e (van al dev container)
verify: _dependencias
    npm run verify:ci
    @just seguridad

# Secretos (gitleaks y los cifrados de sops) y vulnerabilidades conocidas (osv-scanner)
[private]
seguridad: secretos-cifrados
    if git rev-parse --git-dir > /dev/null 2>&1; then gitleaks git --redact --no-banner .; else gitleaks dir --redact --no-banner .; fi
    osv-scanner scan source -r . || [ $? -eq 128 ]

# Sin clave (vale en CI, en el hook y en el recinto): mise.toml sin secretos, cada secretos*.sops.yaml cifrado
# (todos sus valores ENC[…]) y sus nombres en .env.example. Nunca imprime un valor: solo nombres y números de línea.
[private]
[script]
secretos-cifrados:
    fallos=0
    if grep -nE '^[^#]*(\.sops\.|_\.(file|source))' mise.toml; then
      echo "mise.toml: ningún secreto ni fichero de entorno aquí; van en mise.secretos.toml (MISE_ENV=secretos)" >&2
      fallos=1
    fi
    shopt -s nullglob
    # Cada _.file de mise.secretos*.toml apunta a un secretos*.sops.yaml: si apuntara a otro fichero (la clave age, un
    # .env), mise imprimiría su contenido en el error de parseo.
    for m in mise.secretos*.toml; do
      case "$m" in *.local.toml) continue ;; esac
      if grep -qE '^[^#]*_\.source' "$m"; then
        echo "$m: _.source no; solo _.file = { path = \"secretos.sops.yaml\", redact = true }" >&2
        fallos=1
      fi
      while IFS= read -r linea; do
        ruta="$(printf '%s\n' "$linea" | sed -nE 's/.*_\.file[[:space:]]*=[[:space:]]*\{[^}]*path[[:space:]]*=[[:space:]]*"([^"]*)".*/\1/p; s/.*_\.file[[:space:]]*=[[:space:]]*"([^"]*)".*/\1/p')"
        patron='^secretos(\.[a-z0-9-]+)?\.sops\.yaml$'
        if [ "$m" = mise.secretos.toml ]; then patron='^secretos\.sops\.yaml$'; fi
        if ! printf '%s' "$ruta" | grep -qE "$patron"; then
          echo "$m: _.file debe apuntar a secretos.sops.yaml (mise.secretos-<x>.toml: secretos.<x>.sops.yaml), escrito tal cual; apunta a «${ruta:-?}»" >&2
          fallos=1
        fi
      done < <(grep -E '^[^#]*_\.file' "$m")
    done
    for f in secretos*.sops.yaml; do
      if ! grep -q '^sops:' "$f"; then
        echo "$f: no está cifrado (sin metadatos de sops). Sácalo del índice y créalo con: just secretos" >&2
        fallos=1
        continue
      fi
      # Fuera del bloque sops:, cada línea es una clave sin valor o un valor ENC[…].
      claro="$(awk '/^sops:/ { s = 1; next } /^[^[:space:]#]/ { s = 0 } s || /^[[:space:]]*(#|$)/ { next }
        { l = $0; sub(/^[[:space:]]*(- )?/, "", l)
          if (l ~ /^ENC\[/ || l ~ /^[^:]+:[[:space:]]*ENC\[/ || l ~ /^[^:]+:[[:space:]]*$/) next
          printf "%s ", NR }' "$f")"
      if [ -n "$claro" ]; then
        echo "$f: valores sin cifrar en las líneas $claro(edítalo con just secretos, que cifra al guardar). Un valor vacío (\"\") también cuenta: sops no lo cifra y mise no puede cargar el fichero; borra la línea o pon un valor." >&2
        fallos=1
      fi
      for n in $(awk -F: '/^[A-Za-z_][A-Za-z0-9_]*:/ && $1 != "sops" { print $1 }' "$f"); do
        if ! grep -qE "^[[:space:]]*(export[[:space:]]+)?$n=" .env.example 2>/dev/null; then
          echo "$f: $n no está en .env.example (añade el nombre, sin valor)" >&2
          fallos=1
        fi
      done
    done
    exit "$fallos"

# Secretos cifrados (sops + age): editar (por defecto), destinatarios (tras cambiar .sops.yaml), rotar o subir NOMBRE
# a producción. Solo Miguel
[script]
secretos accion="editar" fichero="secretos.sops.yaml":
    if [ -n "${SANDBOX_RUNTIME:-}" ] || [ -n "${CI:-}" ]; then
      echo "just secretos no se ejecuta en el recinto ni en CI: los secretos los descifra solo Miguel" >&2
      exit 1
    fi
    clave="${MISE_SOPS_AGE_KEY_FILE:-$HOME/.config/age/clave.txt}"
    if [ ! -r "$clave" ]; then
      echo "Falta la clave age en $clave." >&2
      echo "Recupérala de tu respaldo a esa ruta con permisos 600. Si no eres Miguel: genera la tuya" >&2
      echo "(age-keygen -o $clave) y pide que añadan tu clave pública al .sops.yaml de este repo." >&2
      exit 1
    fi
    export SOPS_AGE_KEY_FILE="$clave"
    case "$1" in
      editar)
        # sops edit escribe el texto claro en un temporal: fuera de $TMPDIR, que el recinto de los agentes lee.
        base="${XDG_CONFIG_HOME:-$HOME/.config}/sops"
        mkdir -p "$base" && chmod 700 "$base"
        TMPDIR="$(mktemp -d "$base/editar.XXXXXX")"
        export TMPDIR
        trap 'rm -rf "$TMPDIR"' EXIT
        if [ ! -f "$2" ]; then
          # Nuevo: con los nombres de .env.example (menos COMMIT) y valores vacíos, ya cifrado.
          nombres="$(grep -oE '^[A-Za-z_][A-Za-z0-9_]*=' .env.example 2>/dev/null | tr -d = | grep -vx COMMIT || true)"
          if [ -n "$nombres" ]; then printf '%s: ""\n' $nombres; else echo '{}'; fi \
            | sops encrypt --filename-override "$2" > "$TMPDIR/nuevo"
          mv "$TMPDIR/nuevo" "$2"
        fi
        sops edit "$2"
        ;;
      destinatarios) sops updatekeys --yes "$2" ;;
      rotar) sops rotate --in-place "$2" ;;
      subir)
        # Pone UN secreto de la app en producción, por una tubería: ni en pantalla, ni en un argumento (ps), ni en disco.
        # just deploy nunca sube secretos: esto lo lanza Miguel, una vez por secreto y destino.
        n="$2"
        if [ "$n" = secretos.sops.yaml ] || ! printf '%s' "$n" | grep -qE '^[A-Za-z_][A-Za-z0-9_]*$'; then
          echo "Uso: just secretos subir <NOMBRE> (un nombre de secretos.sops.yaml)" >&2
          exit 1
        fi
        echo "no aplica en este stack: cada plataforma tiene su orden; la guía, con la de cada una:" >&2
        echo "  https://github.com/mordonez/obrador-estandar/blob/main/skills/adoptar-estandar/secretos-en-produccion.md" >&2
        exit 1
        ;;
      *) echo "Acción desconocida: $1 (editar, destinatarios, rotar o subir)" >&2; exit 1 ;;
    esac

# Despliega: sin argumentos enseña el plan; con --confirmado despliega. Nunca lo lanza un agente
[script]
deploy *args:
    echo "no aplica: ldev no se despliega"
