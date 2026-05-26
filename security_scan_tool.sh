#!/usr/bin/env bash
set -u

# security-scan.sh
# Scanner interactivo para proyectos PHP/JS.
# Detecta herramientas disponibles, ofrece instalación y ejecuta las que estén presentes.

APP_NAME="security-scan"
OUT_DIR="security-reports"
NON_INTERACTIVE=0
AUTO_INSTALL=0
SKIP_INSTALL=0
ROOT_DIR="."

usage() {
  cat <<EOF
Uso:
  ./security-scan.sh [opciones]

Opciones:
  --path DIR          Ruta del proyecto a escanear. Default: .
  --out DIR           Carpeta de reportes. Default: security-reports
  --yes               Intentar instalar herramientas faltantes sin preguntar.
  --no-install        No preguntar por instalaciones; saltar herramientas faltantes.
  --non-interactive   No hacer preguntas. Similar a --no-install.
  -h, --help          Mostrar ayuda.

Ejemplos:
  ./security-scan.sh
  ./security-scan.sh --path /ruta/proyecto
  ./security-scan.sh --yes
  ./security-scan.sh --no-install
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    --path)
      ROOT_DIR="$2"
      shift 2
      ;;
    --out)
      OUT_DIR="$2"
      shift 2
      ;;
    --yes)
      AUTO_INSTALL=1
      shift
      ;;
    --no-install)
      SKIP_INSTALL=1
      shift
      ;;
    --non-interactive)
      NON_INTERACTIVE=1
      SKIP_INSTALL=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Opción desconocida: $1"
      usage
      exit 1
      ;;
  esac
done

ROOT_DIR="$(cd "$ROOT_DIR" 2>/dev/null && pwd)" || {
  echo "No se pudo acceder a la ruta indicada."
  exit 1
}

OUT_DIR="$(pwd)/$OUT_DIR"
mkdir -p "$OUT_DIR"

log() { printf '%s\n' "$*"; }
warn() { printf 'WARN: %s\n' "$*"; }
ok() { printf 'OK: %s\n' "$*"; }

has_cmd() {
  command -v "$1" >/dev/null 2>&1
}

ask_yes_no() {
  local prompt="$1"
  local default="${2:-n}"

  if [ "$NON_INTERACTIVE" -eq 1 ]; then
    return 1
  fi

  if [ "$AUTO_INSTALL" -eq 1 ]; then
    return 0
  fi

  if [ "$SKIP_INSTALL" -eq 1 ]; then
    return 1
  fi

  local answer
  if [ "$default" = "y" ]; then
    read -r -p "$prompt [Y/n]: " answer
    answer="${answer:-y}"
  else
    read -r -p "$prompt [y/N]: " answer
    answer="${answer:-n}"
  fi

  case "$answer" in
    y|Y|yes|YES|s|S|si|SI|sí|Sí) return 0 ;;
    *) return 1 ;;
  esac
}

detect_os() {
  case "$(uname -s)" in
    Darwin) echo "macos" ;;
    Linux) echo "linux" ;;
    MINGW*|MSYS*|CYGWIN*) echo "windows" ;;
    *) echo "unknown" ;;
  esac
}

pkg_manager() {
  if has_cmd brew; then echo "brew"; return; fi
  if has_cmd apt-get; then echo "apt"; return; fi
  if has_cmd dnf; then echo "dnf"; return; fi
  if has_cmd yum; then echo "yum"; return; fi
  if has_cmd pacman; then echo "pacman"; return; fi
  echo "unknown"
}

install_with_brew() {
  local tool="$1"
  case "$tool" in
    gitleaks) brew install gitleaks ;;
    trufflehog) brew install trufflehog ;;
    semgrep) brew install semgrep || python3 -m pip install --user semgrep ;;
    jq) brew install jq ;;
    composer) brew install composer ;;
    node) brew install node ;;
    *) return 1 ;;
  esac
}

install_with_apt() {
  local tool="$1"
  case "$tool" in
    jq) sudo apt-get update && sudo apt-get install -y jq ;;
    composer) sudo apt-get update && sudo apt-get install -y composer ;;
    node) sudo apt-get update && sudo apt-get install -y nodejs npm ;;
    semgrep) python3 -m pip install --user semgrep ;;
    gitleaks)
      warn "Instalación automática de gitleaks con apt no está configurada. Usa el release oficial o Docker."
      return 1
      ;;
    trufflehog)
      warn "Instalación automática de trufflehog con apt no está configurada. Usa el release oficial o Docker."
      return 1
      ;;
    *) return 1 ;;
  esac
}

install_tool() {
  local tool="$1"
  local pm
  pm="$(pkg_manager)"

  log "Intentando instalar: $tool"
  case "$pm" in
    brew) install_with_brew "$tool" ;;
    apt) install_with_apt "$tool" ;;
    *)
      warn "No conozco un instalador automático para tu sistema. Instala '$tool' manualmente."
      return 1
      ;;
  esac
}

ensure_tool() {
  local tool="$1"
  local label="$2"

  if has_cmd "$tool"; then
    ok "$label disponible: $(command -v "$tool")"
    return 0
  fi

  warn "$label no está instalado."
  if ask_yes_no "¿Quieres intentar instalar $label ahora?" "n"; then
    if install_tool "$tool" && has_cmd "$tool"; then
      ok "$label instalado."
      return 0
    fi
    warn "No se pudo instalar $label. Se saltará esta prueba."
    return 1
  fi

  warn "Se saltará $label."
  return 1
}

run_scan() {
  local name="$1"
  shift
  local report_txt="$OUT_DIR/$name.txt"

  log ""
  log "==> $name"
  log "Comando: $*"

  set +e
  "$@" > "$report_txt" 2>&1
  local code=$?
  set -e

  log "Exit code: $code"
  log "Reporte: $report_txt"
  return 0
}

run_scan_json() {
  local name="$1"
  local report_json="$OUT_DIR/$name.json"
  shift

  log ""
  log "==> $name"
  log "Comando: $*"

  set +e
  "$@" > "$report_json" 2> "$OUT_DIR/$name.stderr.txt"
  local code=$?
  set -e

  log "Exit code: $code"
  log "Reporte: $report_json"
  return 0
}

project_has_php() {
  [ -f "$ROOT_DIR/composer.json" ] || find "$ROOT_DIR" -maxdepth 3 -name '*.php' | grep -q .
}

project_has_js() {
  [ -f "$ROOT_DIR/package.json" ] || find "$ROOT_DIR" -maxdepth 3 \( -name '*.js' -o -name '*.ts' -o -name '*.jsx' -o -name '*.tsx' \) | grep -q .
}

scan_file_hygiene() {
  local report="$OUT_DIR/file-hygiene.txt"
  log ""
  log "==> file-hygiene"

  {
    echo "Archivos potencialmente sensibles encontrados:"
    find "$ROOT_DIR" \
      -path '*/vendor' -prune -o \
      -path '*/node_modules' -prune -o \
      -path '*/.git' -prune -o \
      -type f \( \
        -name '.env' -o \
        -name '.env.*' -o \
        -name '*.pem' -o \
        -name '*.key' -o \
        -name '*.p12' -o \
        -name '*.pfx' -o \
        -name '*.crt' -o \
        -name '*.sql' -o \
        -name '*.dump' -o \
        -name '*.bak' -o \
        -name '*backup*' -o \
        -name 'id_rsa' -o \
        -name 'id_ed25519' \
      \) -print
  } > "$report" 2>&1

  log "Reporte: $report"
}

scan_grep_patterns() {
  local report="$OUT_DIR/basic-patterns.txt"
  log ""
  log "==> basic-patterns"

  {
    echo "Patrones sospechosos. Revisar manualmente; puede haber falsos positivos."
    echo
    grep -RInE \
      --exclude-dir=.git \
      --exclude-dir=vendor \
      --exclude-dir=node_modules \
      --exclude='*.lock' \
      --exclude='package-lock.json' \
      --exclude='yarn.lock' \
      '(password|passwd|pwd|secret|api[_-]?key|token|private[_-]?key|client[_-]?secret|access[_-]?key|aws_|authorization|bearer)' \
      "$ROOT_DIR" || true
  } > "$report" 2>&1

  log "Reporte: $report"
}

write_summary() {
  local summary="$OUT_DIR/summary.md"
  {
    echo "# Security Scan Summary"
    echo
    echo "Proyecto: $ROOT_DIR"
    echo "Fecha: $(date -u '+%Y-%m-%d %H:%M:%S UTC')"
    echo
    echo "## Reportes generados"
    find "$OUT_DIR" -maxdepth 1 -type f | sort | sed 's#^#- #' || true
    echo
    echo "## Siguiente paso recomendado"
    echo "Revisar primero gitleaks, trufflehog, semgrep y los audits de dependencias."
    echo "Nunca pegar secretos completos en tickets o reportes. Rotar/revocar cualquier credencial real encontrada."
  } > "$summary"

  log ""
  log "Resumen: $summary"
}

main() {
  log "$APP_NAME"
  log "Sistema: $(detect_os)"
  log "Proyecto: $ROOT_DIR"
  log "Reportes: $OUT_DIR"

  cd "$ROOT_DIR" || exit 1

  # Herramientas base y escaneo de secretos.
  if ensure_tool gitleaks "Gitleaks"; then
    run_scan "gitleaks-detect" gitleaks detect --source "$ROOT_DIR" --redact --verbose
  fi

  if ensure_tool trufflehog "TruffleHog"; then
    run_scan_json "trufflehog-git" trufflehog git "file://$ROOT_DIR" --json --no-update
  fi

  # Semgrep: SAST y secrets.
  if ensure_tool semgrep "Semgrep"; then
    run_scan_json "semgrep" semgrep scan \
      --config p/security-audit \
      --config p/secrets \
      --config p/php \
      --config p/javascript \
      --json \
      "$ROOT_DIR"
  fi

  # PHP.
  if project_has_php; then
    log ""
    log "Proyecto PHP detectado."

    if [ -f "$ROOT_DIR/composer.lock" ]; then
      if ensure_tool composer "Composer"; then
        run_scan_json "composer-audit" composer audit --format=json
      fi
    else
      warn "No hay composer.lock; se salta composer audit."
    fi

    if [ -x "$ROOT_DIR/vendor/bin/phpstan" ]; then
      run_scan "phpstan" "$ROOT_DIR/vendor/bin/phpstan" analyse --no-progress
    else
      warn "PHPStan no está instalado en vendor/bin/phpstan. Se salta."
      if [ -f "$ROOT_DIR/composer.json" ] && ask_yes_no "¿Quieres instalar phpstan como dependencia dev del proyecto?" "n"; then
        composer require --dev phpstan/phpstan
        [ -x "$ROOT_DIR/vendor/bin/phpstan" ] && run_scan "phpstan" "$ROOT_DIR/vendor/bin/phpstan" analyse --no-progress
      fi
    fi
  fi

  # JS / Node.
  if project_has_js; then
    log ""
    log "Proyecto JS/TS detectado."

    if [ -f "$ROOT_DIR/package-lock.json" ]; then
      if ensure_tool npm "npm"; then
        run_scan_json "npm-audit" npm audit --json
      fi
    else
      warn "No hay package-lock.json; npm audit puede ser menos confiable o no aplicar."
    fi

    if [ -f "$ROOT_DIR/package.json" ]; then
      if ensure_tool npx "npx"; then
        if [ -f "$ROOT_DIR/eslint.config.js" ] || [ -f "$ROOT_DIR/.eslintrc" ] || [ -f "$ROOT_DIR/.eslintrc.json" ] || [ -f "$ROOT_DIR/.eslintrc.js" ]; then
          run_scan "eslint" npx eslint .
        else
          warn "No se detectó configuración de ESLint. Se salta ESLint para evitar modificar el proyecto."
        fi
      fi
    fi
  fi

  # Fallbacks propios, sin dependencias externas.
  scan_file_hygiene
  scan_grep_patterns
  write_summary

  log ""
  ok "Escaneo finalizado. Revisa la carpeta: $OUT_DIR"
}

main "$@"
