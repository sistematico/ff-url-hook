#!/usr/bin/env bash
# install.sh — Instala o tab-exporter native messaging host e assina a extensão

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(dirname "$SCRIPT_DIR")"
MANIFEST_DIR="$HOME/.mozilla/native-messaging-hosts"
BIN_DIR="$HOME/.local/bin"
DIST_DIR="$ROOT_DIR/dist"

# ─── Cores ────────────────────────────────────────────────────────────────────
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

ok()   { echo -e "${GREEN}✓${NC} $*"; }
info() { echo -e "${YELLOW}→${NC} $*"; }
err()  { echo -e "${RED}✗${NC} $*"; exit 1; }

# ─── 1. Native host ───────────────────────────────────────────────────────────
info "Instalando native host..."

install -Dm755 "$SCRIPT_DIR/tab_exporter.py"  "$BIN_DIR/tab_exporter.py"
install -Dm755 "$SCRIPT_DIR/url-detector.sh" "$BIN_DIR/url-detector.sh"

mkdir -p "$MANIFEST_DIR"
sed "s|PLACEHOLDER|$BIN_DIR/tab_exporter.py|" \
    "$SCRIPT_DIR/tab_exporter.json" > "$MANIFEST_DIR/tab_exporter.json"

# Remove restos da versão antiga (ff-url-hook)
rm -f "$MANIFEST_DIR/ff_url_hook.json" "$BIN_DIR/ff_url_hook.py"

ok "Native host:  $BIN_DIR/tab_exporter.py"
ok "Manifest:     $MANIFEST_DIR/tab_exporter.json"
ok "Detector:     $BIN_DIR/url-detector.sh"

# ─── 2. Instala video-down.sh ─────────────────────────────────────────────────
# Não sobrescreve se já existir (ex: symlink gerenciado pelos dotfiles)
if [ -e "$BIN_DIR/video-down.sh" ] || [ -L "$BIN_DIR/video-down.sh" ]; then
    info "video-down.sh já existe em $BIN_DIR — mantido como está"
else
    install -Dm755 "$SCRIPT_DIR/video-down.sh" "$BIN_DIR/video-down.sh"
    ok "video-down:   $BIN_DIR/video-down.sh"
fi

# ─── 3. Assinatura e instalação da extensão ───────────────────────────────────
echo ""
info "Preparando extensão..."

# Verifica se web-ext está disponível
if ! command -v web-ext &>/dev/null; then
    echo ""
    echo -e "${YELLOW}⚠ web-ext não encontrado. Instale com:${NC}"
    echo "    pnpm add --global web-ext"
    echo ""
    echo "Depois rode novamente ou assine manualmente:"
    echo "    web-ext sign --source-dir extension --artifacts-dir dist \\"
    echo "      --api-key=\$AMO_JWT_ISSUER --api-secret=\$AMO_JWT_SECRET \\"
    echo "      --channel=unlisted"
    echo ""
    echo "Ou carregue temporariamente:"
    echo "    about:debugging → Este Firefox → Carregar extensão temporária"
    echo "    Selecione: extension/manifest.json"
    exit 0
fi

# Verifica credenciais AMO
if [ -z "$AMO_JWT_ISSUER" ] || [ -z "$AMO_JWT_SECRET" ]; then
    echo ""
    echo -e "${YELLOW}⚠ Credenciais AMO não encontradas.${NC}"
    echo "  Exporte antes de rodar:"
    echo "    export AMO_JWT_ISSUER=user:xxxx"
    echo "    export AMO_JWT_SECRET=xxxxxxxxxxxxxxxx"
    echo ""
    echo "  Gere em: addons.mozilla.org → Developer Hub → API Keys"
    echo ""
    echo "Ou carregue temporariamente:"
    echo "    about:debugging → Este Firefox → Carregar extensão temporária"
    echo "    Selecione: extension/manifest.json"
    exit 0
fi

mkdir -p "$DIST_DIR"

info "Assinando extensão via AMO (self-distributed)..."
web-ext sign \
    --source-dir "$ROOT_DIR/extension" \
    --artifacts-dir "$DIST_DIR" \
    --api-key="$AMO_JWT_ISSUER" \
    --api-secret="$AMO_JWT_SECRET" \
    --channel=unlisted

# Pega o .xpi gerado
XPI=$(find "$DIST_DIR" -name "*.xpi" | head -n1)

if [ -z "$XPI" ]; then
    err "Assinatura falhou — nenhum .xpi encontrado em $DIST_DIR"
fi

ok "Extensão assinada: $XPI"
echo ""
echo "Instale no Firefox:"
echo "  about:addons → ⚙ → Instalar extensão de arquivo"
echo "  Selecione: $XPI"
