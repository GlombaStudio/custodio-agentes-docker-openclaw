#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/lib/common.sh"

STATE_MODE="preserve"
PURGE_GITHUB="no"
PURGE_DRIVE="no"

if [ "$#" -eq 0 ]; then
  :
else
  for arg in "$@"; do
    if should_clean_state "$arg"; then
      STATE_MODE="clean"
    elif should_purge_github "$arg"; then
      PURGE_GITHUB="yes"
    elif should_purge_drive "$arg"; then
      PURGE_DRIVE="yes"
    elif [ "$arg" = "--help" ] || [ "$arg" = "-h" ]; then
      cat <<'EOF'
Uso:
  ./install.sh
  ./install.sh --clean-state
  ./install.sh --clean-state --purge-github --purge-drive

Opciones:
  --clean-state    elimina el estado previo de la instalacion de Custodio antes de instalar.
  --purge-github   elimina snapshots remotos en GitHub antes de iniciar limpio.
  --purge-drive    elimina snapshots remotos en Drive antes de iniciar limpio.
  --purgue-github  alias tolerado de --purge-github.
  --purgue-drive   alias tolerado de --purge-drive.
EOF
      exit 0
    else
      die "opcion no soportada: $arg"
    fi
  done
fi

detect_docker
detect_paths
ensure_dependencies
load_existing_remote_config
install_runtime "install" "$STATE_MODE"
purge_selected_remotes "$PURGE_GITHUB" "$PURGE_DRIVE"
print_post_install_notes "$STATE_MODE"
