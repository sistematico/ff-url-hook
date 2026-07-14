#!/usr/bin/env bash
# release.sh — Bumpa a versão, assina na AMO e gera o .xpi em dist/
#
# Uso:
#   ./release.sh            # bump patch  (2.0.1 → 2.0.2)
#   ./release.sh minor      # bump minor  (2.0.1 → 2.1.0)
#   ./release.sh major      # bump major  (2.0.1 → 3.0.0)
#   ./release.sh 2.5.0      # versão explícita
#   ./release.sh --no-bump  # assina a versão atual do manifest.json
#
# Requer: web-ext, python3 e as variáveis AMO_JWT_ISSUER / AMO_JWT_SECRET.

set -e

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MANIFEST="$ROOT_DIR/extension/manifest.json"
DIST_DIR="$ROOT_DIR/dist"

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

ok()   { echo -e "${GREEN}✓${NC} $*"; }
info() { echo -e "${YELLOW}→${NC} $*"; }
err()  { echo -e "${RED}✗${NC} $*"; exit 1; }

# ─── Pré-requisitos ───────────────────────────────────────────────────────────
command -v web-ext &>/dev/null || err "web-ext não encontrado (pnpm add --global web-ext)"
[ -n "$AMO_JWT_ISSUER" ] && [ -n "$AMO_JWT_SECRET" ] || \
    err "Exporte AMO_JWT_ISSUER e AMO_JWT_SECRET (addons.mozilla.org → Developer Hub → API Keys)"

# ─── Versão ───────────────────────────────────────────────────────────────────
CURRENT=$(python3 -c "import json; print(json.load(open('$MANIFEST'))['version'])")
BUMP="${1:-patch}"

case "$BUMP" in
    --no-bump)
        NEW="$CURRENT"
        ;;
    major|minor|patch)
        IFS=. read -r MA MI PA <<< "$CURRENT"
        case "$BUMP" in
            major) NEW="$((MA + 1)).0.0" ;;
            minor) NEW="$MA.$((MI + 1)).0" ;;
            patch) NEW="$MA.$MI.$((PA + 1))" ;;
        esac
        ;;
    *)
        [[ "$BUMP" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || err "Argumento inválido: $BUMP (use major, minor, patch, --no-bump ou X.Y.Z)"
        NEW="$BUMP"
        ;;
esac

if [ "$NEW" != "$CURRENT" ]; then
    python3 - "$MANIFEST" "$NEW" <<'EOF'
import json, sys
path, version = sys.argv[1], sys.argv[2]
with open(path) as f:
    manifest = json.load(f)
manifest["version"] = version
with open(path, "w") as f:
    json.dump(manifest, f, indent=2, ensure_ascii=False)
    f.write("\n")
EOF
    ok "Versão: $CURRENT → $NEW"
else
    info "Mantendo versão atual: $CURRENT"
fi

# ─── Assinatura ───────────────────────────────────────────────────────────────
info "Enviando para a AMO (unlisted)..."

web-ext sign \
    --source-dir "$ROOT_DIR/extension" \
    --artifacts-dir "$DIST_DIR" \
    --api-key="$AMO_JWT_ISSUER" \
    --api-secret="$AMO_JWT_SECRET" \
    --channel=unlisted

XPI=$(find "$DIST_DIR" -name "*-$NEW.xpi" | head -n1)
[ -n "$XPI" ] || err "Assinatura falhou — nenhum .xpi da versão $NEW em $DIST_DIR"

ok "Extensão assinada: $XPI"
echo ""
echo "Instale no Firefox:"
echo "  about:addons → ⚙ → Instalar extensão de arquivo"
echo "  Selecione: $XPI"
echo ""
info "Não esqueça de commitar o bump do manifest.json:"
echo "  git add extension/manifest.json && git commit -m \"chore: release v$NEW\""
