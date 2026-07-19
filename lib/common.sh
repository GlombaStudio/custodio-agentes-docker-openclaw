#!/usr/bin/env bash
set -euo pipefail

COMMON_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BUNDLE_ROOT="$(cd "$COMMON_DIR/.." && pwd)"
RUNTIME_ROOT="$BUNDLE_ROOT/runtime"

log() {
  printf '[custodio-installer] %s\n' "$*"
}

die() {
  printf '[custodio-installer] ERROR: %s\n' "$*" >&2
  exit 1
}

require_command() {
  command -v "$1" >/dev/null 2>&1 || die "falta dependencia requerida: $1"
}

ensure_line_in_file() {
  local file_path="$1"
  local expected_line="$2"
  mkdir -p "$(dirname "$file_path")"
  touch "$file_path"
  if ! grep -Fqx "$expected_line" "$file_path"; then
    printf '\n%s\n' "$expected_line" >>"$file_path"
  fi
}

detect_docker() {
  if [ -f "/.dockerenv" ]; then
    return 0
  fi
  if grep -qiE '(docker|containerd|kubepods)' /proc/1/cgroup 2>/dev/null; then
    return 0
  fi
  [ "${CUSTODIO_ALLOW_NON_DOCKER:-0}" = "1" ] || die "este paquete esta pensado para instalarse dentro del contenedor Docker de OpenClaw"
}

detect_openclaw_root() {
  OPENCLAW_ROOT_EFFECTIVE="${OPENCLAW_ROOT:-/home/node/.openclaw}"
  [ -d "$OPENCLAW_ROOT_EFFECTIVE" ] || die "no existe OPENCLAW_ROOT esperado: $OPENCLAW_ROOT_EFFECTIVE"

  if [ ! -d "$OPENCLAW_ROOT_EFFECTIVE/agents" ] && [ ! -d "$OPENCLAW_ROOT_EFFECTIVE/workspace" ] && [ ! -d "$OPENCLAW_ROOT_EFFECTIVE/workspace-custodio" ]; then
    die "la ruta $OPENCLAW_ROOT_EFFECTIVE no parece una instalacion valida de OpenClaw"
  fi
}

choose_default_bin_dir() {
  local preferred_dir
  local path_dir
  preferred_dir="$OPENCLAW_ROOT_EFFECTIVE/tools/bin"

  if mkdir -p "$preferred_dir" 2>/dev/null; then
    if [ -w "$preferred_dir" ]; then
      printf '%s\n' "$preferred_dir"
      return 0
    fi
  fi

  IFS=':' read -r -a path_entries <<<"${PATH:-}"
  for path_dir in "${path_entries[@]}"; do
    [ -n "$path_dir" ] || continue
    [ -d "$path_dir" ] || continue
    [ -w "$path_dir" ] || continue
    case "$path_dir" in
      */codex-path) continue ;;
    esac
    printf '%s\n' "$path_dir"
    return 0
  done
  printf '%s\n' "$HOME/.local/bin"
}

collect_install_bin_dirs() {
  local path_dir
  local preferred_dir
  local -a path_entries candidate_dirs
  preferred_dir="$OPENCLAW_ROOT_EFFECTIVE/tools/bin"

  if mkdir -p "$preferred_dir" 2>/dev/null; then
    if [ -w "$preferred_dir" ]; then
      candidate_dirs+=("$preferred_dir")
    fi
  fi

  IFS=':' read -r -a path_entries <<<"${PATH:-}"
  for path_dir in "${path_entries[@]}"; do
    [ -n "$path_dir" ] || continue
    [ -d "$path_dir" ] || continue
    [ -w "$path_dir" ] || continue
    case "$path_dir" in
      */codex-path) continue ;;
    esac
    candidate_dirs+=("$path_dir")
  done

  candidate_dirs+=("$HOME/.local/bin")

  printf '%s\n' "${candidate_dirs[@]}" | awk '!seen[$0]++'
}

detect_paths() {
  detect_openclaw_root
  INSTALL_ROOT="${CUSTODIO_INSTALL_ROOT:-$OPENCLAW_ROOT_EFFECTIVE/tools/custodio}"
  DATA_ROOT="${CUSTODIO_DATA_ROOT:-$OPENCLAW_ROOT_EFFECTIVE/custodio-data}"
  BIN_DIR="${CUSTODIO_BIN_DIR:-$(choose_default_bin_dir)}"
  mapfile -t INSTALL_BIN_DIRS < <(collect_install_bin_dirs)
}

load_existing_remote_config() {
  PURGE_GITHUB_REPO="${CUSTODIO_GITHUB_REPO:-}"
  PURGE_DRIVE_TARGET="${CUSTODIO_DRIVE_TARGET:-}"
  PURGE_GITHUB_BRANCH="${CUSTODIO_GITHUB_BRANCH:-main}"

  local candidate CONFIG_GITHUB_REPO CONFIG_DRIVE_TARGET
  for candidate in \
    "$DATA_ROOT/state/config.env" \
    "$INSTALL_ROOT/emergency/state/config.env" \
    "$OPENCLAW_ROOT_EFFECTIVE/workspace-custodio/emergency/state/config.env"
  do
    [ -f "$candidate" ] || continue
    CONFIG_GITHUB_REPO=""
    CONFIG_DRIVE_TARGET=""
    # shellcheck disable=SC1090
    source "$candidate"
    [ -n "$PURGE_GITHUB_REPO" ] || PURGE_GITHUB_REPO="${CONFIG_GITHUB_REPO:-}"
    [ -n "$PURGE_DRIVE_TARGET" ] || PURGE_DRIVE_TARGET="${CONFIG_DRIVE_TARGET:-}"
    [ -n "$PURGE_GITHUB_REPO" ] && [ -n "$PURGE_DRIVE_TARGET" ] && break
  done
}

should_clean_state() {
  case "${1:-}" in
    --clean-state|--factory-reset) return 0 ;;
    *) return 1 ;;
  esac
}

should_purge_github() {
  case "${1:-}" in
    --purge-github|--purgue-github) return 0 ;;
    *) return 1 ;;
  esac
}

should_purge_drive() {
  case "${1:-}" in
    --purge-drive|--purgue-drive) return 0 ;;
    *) return 1 ;;
  esac
}

ensure_dependencies() {
  require_command bash
  require_command tar
  require_command gzip
  require_command openssl
  require_command git
}

rclone_effective_bin() {
  if [ -x "$BUNDLE_ROOT/runtime/vendor/rclone/current/rclone" ]; then
    printf '%s\n' "$BUNDLE_ROOT/runtime/vendor/rclone/current/rclone"
    return 0
  fi
  if command -v rclone >/dev/null 2>&1; then
    command -v rclone
    return 0
  fi
  return 1
}

ensure_runtime_present() {
  [ -d "$RUNTIME_ROOT" ] || die "no existe runtime del bundle en $RUNTIME_ROOT"
  [ -f "$RUNTIME_ROOT/custodio" ] || die "faltan archivos del runtime: custodio"
  [ -f "$RUNTIME_ROOT/bin/custodio-menu" ] || die "faltan archivos del runtime: custodio-menu"
  [ -f "$RUNTIME_ROOT/bin/custodio-engine" ] || die "faltan archivos del runtime: custodio-engine"
  [ -f "$RUNTIME_ROOT/bin/custodio-wizard" ] || die "faltan archivos del runtime: custodio-wizard"
}

copy_tree() {
  local src="$1"
  local dest="$2"
  mkdir -p "$dest"
  tar -C "$src" -cf - . | tar -C "$dest" -xf -
}

write_launcher() {
  local target_path="$1"
  local exec_path="$2"
  cat >"$target_path" <<EOF
#!/usr/bin/env bash
set -euo pipefail
export OPENCLAW_ROOT="\${OPENCLAW_ROOT:-$OPENCLAW_ROOT_EFFECTIVE}"
export EMERGENCY_ROOT="\${EMERGENCY_ROOT:-$DATA_ROOT}"
exec "$exec_path" "\$@"
EOF
  chmod 755 "$target_path"
}

write_install_metadata() {
  local mode="$1"
  local meta_path="$INSTALL_ROOT/install-meta.env"
  cat >"$meta_path" <<EOF
installed_at=$(date -u +"%Y-%m-%dT%H:%M:%SZ")
install_mode=$mode
openclaw_root=$OPENCLAW_ROOT_EFFECTIVE
install_root=$INSTALL_ROOT
data_root=$DATA_ROOT
bin_dir=$BIN_DIR
EOF
}

migrate_legacy_state_if_needed() {
  local candidate subdir
  [ -d "$DATA_ROOT" ] || mkdir -p "$DATA_ROOT"

  for candidate in \
    "$INSTALL_ROOT/emergency" \
    "$OPENCLAW_ROOT_EFFECTIVE/workspace-custodio/emergency"
  do
    [ -d "$candidate" ] || continue
    for subdir in local github-mirror state restores; do
      [ -d "$candidate/$subdir" ] || continue
      if ! find "$DATA_ROOT/$subdir" -mindepth 1 -print -quit 2>/dev/null | grep -q .; then
        if find "$candidate/$subdir" -mindepth 1 -print -quit 2>/dev/null | grep -q .; then
          log "Migrando $subdir desde $candidate/$subdir a $DATA_ROOT/$subdir"
          copy_tree "$candidate/$subdir" "$DATA_ROOT/$subdir"
        fi
      fi
    done
  done
}

ensure_shell_path_registration() {
  local export_line=""
  case "$BIN_DIR" in
    /usr/local/bin|/usr/bin|/bin|/usr/local/games|/usr/games)
      return 0
      ;;
    *)
      export_line="export PATH=\"$BIN_DIR:\$PATH\""
      ensure_line_in_file "$HOME/.bashrc" "$export_line"
      ensure_line_in_file "$HOME/.profile" "$export_line"
      ;;
  esac
}

purge_github_remote_backups() {
  [ -n "${PURGE_GITHUB_REPO:-}" ] || die "no hay repo GitHub configurado para purga"
  [ -n "${CUSTODIO_GITHUB_TOKEN:-}" ] || die "falta CUSTODIO_GITHUB_TOKEN para purgar GitHub"

  local auth_repo tmpdir changed="no" tracked_count
  auth_repo="$(printf '%s' "$PURGE_GITHUB_REPO" | sed "s#https://#https://x-access-token:${CUSTODIO_GITHUB_TOKEN}@#")"
  tmpdir="$(mktemp -d)"
  git clone --depth 1 --branch "$PURGE_GITHUB_BRANCH" "$auth_repo" "$tmpdir" >/dev/null 2>&1 || {
    rm -rf "$tmpdir"
    die "no pude clonar el repo GitHub para purga"
  }

  (
    cd "$tmpdir"
    tracked_count="$(git ls-files | wc -l | tr -d ' ')"
    if [ "${tracked_count:-0}" -gt 0 ]; then
      git ls-files -z | xargs -0 git rm -f -r -- >/dev/null 2>&1 || true
    fi
    if ! git diff --cached --quiet; then
      git -c user.name='Custodio' -c user.email='custodio@local' commit -m 'Purge remote backups for clean install' >/dev/null 2>&1
      git push origin HEAD:"$PURGE_GITHUB_BRANCH" >/dev/null 2>&1
      changed="yes"
    fi
    printf '%s\n' "$changed" >"$tmpdir/.purge-result"
  )

  changed="$(cat "$tmpdir/.purge-result" 2>/dev/null || printf 'no')"
  rm -rf "$tmpdir"
  log "GitHub purgado: ${PURGE_GITHUB_REPO} (cambios=$changed)"
}

purge_drive_remote_backups() {
  [ -n "${PURGE_DRIVE_TARGET:-}" ] || die "no hay target Drive configurado para purga"

  local rc remote_root
  rc="$(rclone_effective_bin)" || die "no encontre rclone para purgar Drive"
  remote_root="${PURGE_DRIVE_TARGET%/}"
  "$rc" delete "$remote_root" >/dev/null 2>&1 || die "fallo borrado de archivos Drive en $remote_root"
  "$rc" rmdirs "$remote_root" --leave-root >/dev/null 2>&1 || die "fallo limpieza de directorios Drive en $remote_root"
  log "Drive purgado: ${PURGE_DRIVE_TARGET} (modo=contenido_total)"
}

purge_selected_remotes() {
  local purge_github="${1:-no}"
  local purge_drive="${2:-no}"

  if [ "$purge_github" = "yes" ]; then
    purge_github_remote_backups
  fi
  if [ "$purge_drive" = "yes" ]; then
    purge_drive_remote_backups
  fi
}

install_runtime() {
  local mode="$1"
  local clean_state="${2:-preserve}"
  local launcher_dir
  ensure_runtime_present

  if [ "$clean_state" = "clean" ]; then
    rm -rf "$INSTALL_ROOT"
    rm -rf "$DATA_ROOT"
  fi

  mkdir -p "$INSTALL_ROOT" "$BIN_DIR" "$DATA_ROOT"
  for launcher_dir in "${INSTALL_BIN_DIRS[@]}"; do
    mkdir -p "$launcher_dir"
  done

  rm -rf "$INSTALL_ROOT/bin" "$INSTALL_ROOT/docs" "$INSTALL_ROOT/vendor" "$INSTALL_ROOT/custodio"
  mkdir -p "$INSTALL_ROOT/bin" "$INSTALL_ROOT/docs"
  copy_tree "$RUNTIME_ROOT" "$INSTALL_ROOT"

  mkdir -p \
    "$DATA_ROOT/local" \
    "$DATA_ROOT/local/nonsensitive" \
    "$DATA_ROOT/local/openclaw" \
    "$DATA_ROOT/local/sensitive" \
    "$DATA_ROOT/restores" \
    "$DATA_ROOT/tmp" \
    "$DATA_ROOT/github-mirror" \
    "$DATA_ROOT/state/catalog" \
    "$DATA_ROOT/state/scopes"

  if [ "$clean_state" != "clean" ]; then
    migrate_legacy_state_if_needed
  fi

  chmod 755 "$INSTALL_ROOT/custodio" "$INSTALL_ROOT/bin/custodio-menu" "$INSTALL_ROOT/bin/custodio-engine" "$INSTALL_ROOT/bin/custodio-wizard"
  [ -f "$INSTALL_ROOT/vendor/rclone/current/rclone" ] && chmod 755 "$INSTALL_ROOT/vendor/rclone/current/rclone"

  for launcher_dir in "${INSTALL_BIN_DIRS[@]}"; do
    write_launcher "$launcher_dir/custodio" "$INSTALL_ROOT/custodio"
    write_launcher "$launcher_dir/custodio-engine" "$INSTALL_ROOT/bin/custodio-engine"
  done
  write_install_metadata "$mode"
  ensure_shell_path_registration
}

print_post_install_notes() {
  local clean_state="${1:-preserve}"
  cat <<EOF
Instalacion lista

- OpenClaw root: $OPENCLAW_ROOT_EFFECTIVE
- Custodio instalado en: $INSTALL_ROOT
- Datos/estado de Custodio en: $DATA_ROOT
- Launchers creados en: $BIN_DIR
- Launchers adicionales en PATH: ${INSTALL_BIN_DIRS[*]}
- Modo de estado: $clean_state

Comandos principales:
- custodio --help
- custodio status
- custodio wizard

Si tu shell actual no encuentra 'custodio', verifica que alguna de estas rutas este en el PATH del contenedor: ${INSTALL_BIN_DIRS[*]}
Si el instalador agrego ~/.local/bin al PATH, abre una shell nueva o ejecuta: source ~/.bashrc
EOF
}

run_doctor() {
  detect_docker
  detect_paths
  ensure_dependencies
  printf 'Docker: ok\n'
  printf 'OpenClaw root: %s\n' "$OPENCLAW_ROOT_EFFECTIVE"
  printf 'Install root propuesto: %s\n' "$INSTALL_ROOT"
  printf 'Data root propuesto: %s\n' "$DATA_ROOT"
  printf 'Bin dir propuesto: %s\n' "$BIN_DIR"
  if [ -d "$INSTALL_ROOT" ]; then
    printf 'Instalacion existente: si\n'
  else
    printf 'Instalacion existente: no\n'
  fi
  if [ -x "$RUNTIME_ROOT/vendor/rclone/current/rclone" ]; then
    printf 'rclone embebido: si\n'
  else
    printf 'rclone embebido: no\n'
  fi
}
