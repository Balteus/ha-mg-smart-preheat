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

LANG_VAL="${LANGUAGE:-en}"

render_file() {
  local src="$1"
  local dst="$2"
  python3 - "$src" "$dst" "$MG_PREFIX" "$LANG_VAL" "$REPO_ROOT/locales" <<'PY'
import json, pathlib, sys
src, dst, prefix, lang, locales_dir = sys.argv[1:6]
text = pathlib.Path(src).read_text(encoding="utf-8")
text = text.replace("YOUR_MG_PREFIX", prefix)
if lang != "en":
    loc = pathlib.Path(locales_dir) / f"{lang}.json"
    if loc.exists():
        for k, v in json.loads(loc.read_text(encoding="utf-8")).items():
            text = text.replace(k, v)
pathlib.Path(dst).write_text(text, encoding="utf-8")
PY
}

render_file "$REPO_ROOT/packages/mg_smart_preheat.yaml" "$TARGET_DIR/mg_smart_preheat.yaml"
render_file "$REPO_ROOT/dashboards/mg_smart_preheat_dashboard.yaml" "$REPO_ROOT/build/mg_smart_preheat_dashboard.yaml"

echo "Package deployed to: $TARGET_DIR/mg_smart_preheat.yaml (language: $LANG_VAL)"
echo "Rendered dashboard saved to: $REPO_ROOT/build/mg_smart_preheat_dashboard.yaml"