#!/usr/bin/env bash
################################################################################
#
# url-detector.sh — Detecta URLs do Firefox e envia pro video-down
#
# Faz parte do pipeline:
#   Firefox (tabs.onUpdated) → native host → url-detector.sh → video-down.sh
#
# Instalação do native host:
#   Ver tab-exporter/native-host/install.sh
#
################################################################################

VIDEO_DOWN="${HOME}/.local/bin/video-down.sh"
LOG_FILE="${HOME}/.vdown/logs/url-detector.log"

mkdir -p "$(dirname "$LOG_FILE")"

log() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') $*" >> "$LOG_FILE"
}

# ─── YouTube ──────────────────────────────────────────────────────────────────
is_youtube_video() {
    local url="$1"

    # youtube.com/watch?v=XXXXXXXXXXX
    [[ "$url" =~ youtube\.com/watch.*[?\&]v=[a-zA-Z0-9_-]{11} ]] && return 0

    # youtu.be/XXXXXXXXXXX  (short link)
    [[ "$url" =~ youtu\.be/[a-zA-Z0-9_-]{11}([/?]|$) ]] && return 0

    # youtube.com/shorts/XXXXXXXXXXX
    [[ "$url" =~ youtube\.com/shorts/[a-zA-Z0-9_-]{11}([/?]|$) ]] && return 0

    # youtube.com/embed/XXXXXXXXXXX
    [[ "$url" =~ youtube\.com/embed/[a-zA-Z0-9_-]{11}([/?]|$) ]] && return 0

    return 1
}

# ─── Exclui URLs do YouTube que não são vídeos individuais ───────────────────
is_youtube_excluded() {
    local url="$1"

    # Canais
    [[ "$url" =~ youtube\.com/@[^/]+/?$ ]] && return 0
    [[ "$url" =~ youtube\.com/channel/ ]] && return 0
    [[ "$url" =~ youtube\.com/c/ ]] && return 0
    [[ "$url" =~ youtube\.com/user/ ]] && return 0

    # Playlists (sem vídeo específico)
    if [[ "$url" =~ youtube\.com/playlist ]]; then
        [[ ! "$url" =~ [?\&]v= ]] && return 0
    fi

    # Página inicial / pesquisa / conta
    [[ "$url" =~ youtube\.com/?$ ]] && return 0
    [[ "$url" =~ youtube\.com/results ]] && return 0
    [[ "$url" =~ youtube\.com/feed/ ]] && return 0
    [[ "$url" =~ youtube\.com/account ]] && return 0
    [[ "$url" =~ youtube\.com/premium ]] && return 0

    return 1
}

# ─── Pornhub ──────────────────────────────────────────────────────────────────
is_pornhub_video() {
    local url="$1"

    # pornhub.com/view_video.php?viewkey=XXXXX
    [[ "$url" =~ pornhub\.com/view_video\.php.*[?\&]viewkey=[a-zA-Z0-9]+ ]] && return 0

    return 1
}

# ─── XVideos ──────────────────────────────────────────────────────────────────
is_xvideos_video() {
    local url="$1"

    # xvideos.com/videoXXXXX/titulo
    [[ "$url" =~ xvideos\.com/video[0-9]+/ ]] && return 0

    return 1
}

# ─── XHamster ─────────────────────────────────────────────────────────────────
is_xhamster_video() {
    local url="$1"

    # xhamster.com/videos/titulo-XXXXX
    [[ "$url" =~ xhamster\.[a-z]+/videos/[^/?]+-[0-9]+ ]] && return 0

    return 1
}

# ─── Main ─────────────────────────────────────────────────────────────────────
main() {
    local url="$1"

    if [ -z "$url" ]; then
        log "SKIP url vazia"
        exit 0
    fi

    log "CHECK $url"

    local matched=0

    if is_youtube_video "$url"; then
        if is_youtube_excluded "$url"; then
            log "SKIP excluído (YouTube): $url"
            exit 0
        fi
        matched=1
    elif is_pornhub_video "$url"; then
        matched=1
    elif is_xvideos_video "$url"; then
        matched=1
    elif is_xhamster_video "$url"; then
        matched=1
    fi

    if [ "$matched" -eq 0 ]; then
        log "SKIP sem match: $url"
        exit 0
    fi

    log "MATCH enviando para video-down: $url"

    if [ ! -x "$VIDEO_DOWN" ]; then
        log "ERRO video-down não encontrado em $VIDEO_DOWN"
        exit 1
    fi

    nohup "$VIDEO_DOWN" "$url" >> "$LOG_FILE" 2>&1 &

    exit 0
}

main "$1"
