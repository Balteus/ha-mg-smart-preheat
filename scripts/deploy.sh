#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ENV_FILE="$REPO_ROOT/deploy.env"

if [[ ! -f "$ENV_FILE" ]]; then
  echo "Error: Missing deploy.env. Copy deploy.env.example to deploy.env first." >&2
  exit 1
fi

# shellcheck disable=SC1090
source "$ENV_FILE"

if [[ -z "${MG_PREFIX:-}" || "$MG_PREFIX" == "YOUR_MG_PREFIX" ]]; then
  echo "Error: Please set a valid MG_PREFIX in deploy.env." >&2
  exit 1
fi

TARGET_DIR="${HA_PACKAGES_DIR:-$REPO_ROOT/build}"
mkdir -p "$TARGET_DIR" "$REPO_ROOT/build"

sed "s/YOUR_MG_PREFIX/$MG_PREFIX/g" "$REPO_ROOT/packages/mg_smart_preheat.yaml" > "$TARGET_DIR/mg_smart_preheat.yaml"
sed "s/YOUR_MG_PREFIX/$MG_PREFIX/g" "$REPO_ROOT/dashboards/mg_smart_preheat_dashboard.yaml" > "$REPO_ROOT/build/mg_smart_preheat_dashboard.yaml"

echo "Package deployed to: $TARGET_DIR/mg_smart_preheat.yaml"
echo "Rendered dashboard saved to: $REPO_ROOT/build/mg_smart_preheat_dashboard.yaml"