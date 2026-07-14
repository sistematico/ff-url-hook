# tab-exporter

Extensão para Firefox que **copia a URL da aba atual para a área de transferência** e, opcionalmente, **envia vídeos suportados** (YouTube, Pornhub, XVideos, XHamster) para o [video-down](native-host/video-down.sh) via [Native Messaging](https://developer.mozilla.org/en-US/docs/Mozilla/Add-ons/WebExtensions/Native_messaging) — tudo automático, sem nenhum clique.

> Anteriormente chamada **ff-url-hook**.

---

## Como funciona

```
Firefox
 ├─ navegação real (tabs.onUpdated) ──→ copia URL + envia p/ download
 └─ troca de aba (tabs.onActivated) ──→ copia URL (NUNCA baixa)
         └─→ background.js
                 └─→ Native Messaging Host (tab_exporter.py)
                         └─→ url-detector.sh   ← checa critérios
                                 └─→ video-down.sh <url>
```

Regras que evitam downloads duplicados e overhead:

- **Trocar de aba não dispara download** — só copia a URL. Download só acontece em navegação real (URL nova carregada na aba ativa).
- **Sair e voltar para a mesma aba não refaz nada** — a extensão guarda a última URL copiada e a última URL enviada por aba, e ignora repetições.
- O `video-down.sh` ainda tem sua própria deduplicação por hash como segunda camada.

## Menu da extensão (popup)

Clique no ícone da extensão na barra do Firefox para abrir o popup com duas opções:

| Opção                             | Efeito                                              |
| --------------------------------- | --------------------------------------------------- |
| **Copiar URL automaticamente**    | Liga/desliga a cópia da URL para o clipboard        |
| **Baixar vídeos automaticamente** | Liga/desliga o envio para o video-down              |

Assim você pode desativar tudo, ou desativar só o download mantendo a cópia automática da URL. As opções são salvas em `browser.storage.local` e aplicadas imediatamente.

### Padrões de URL detectados (download)

| Site       | Formato                              | Exemplo                                          |
| ---------- | ------------------------------------ | ------------------------------------------------ |
| YouTube    | `youtube.com/watch?v=`               | `youtube.com/watch?v=dQw4w9WgXcQ`               |
| YouTube    | `youtu.be/`                          | `youtu.be/dQw4w9WgXcQ`                           |
| YouTube    | `youtube.com/shorts/`                | `youtube.com/shorts/dQw4w9WgXcQ`                |
| YouTube    | `youtube.com/embed/`                 | `youtube.com/embed/dQw4w9WgXcQ`                 |
| Pornhub    | `pornhub.com/view_video.php?viewkey=`| `pornhub.com/view_video.php?viewkey=ph5e0f3b2a5` |
| XVideos    | `xvideos.com/videoXXXX/`            | `xvideos.com/video12345/titulo`                  |
| XHamster   | `xhamster.com/videos/titulo-XXXX`   | `xhamster.com/videos/titulo-12345678`            |

### URLs ignoradas (YouTube)

- Canais (`/@canal`, `/channel/`, `/c/`, `/user/`)
- Playlists sem vídeo específico (`/playlist?list=`)
- Página inicial, busca, feed, conta, premium

---

## Estrutura

```
tab-exporter/
├── release.sh              ← bumpa versão + assina na AMO
├── extension/
│   ├── manifest.json
│   ├── background.js       ← cópia de URL + dispatch de download
│   ├── popup.html          ← menu com as duas opções
│   ├── popup.js
│   └── icons/
│       └── download.svg    ← ícone (tema Newaita)
└── native-host/
    ├── tab_exporter.py     ← bridge Native Messaging
    ├── tab_exporter.json   ← manifest do host
    ├── url-detector.sh     ← filtra e despacha
    ├── video-down.sh       ← download via yt-dlp (fila, dedup, limites)
    └── install.sh          ← instalador
```

---

## Requisitos

- Firefox 140+
- Python 3.6+
- `yt-dlp` em `~/.local/bin/yt-dlp` (usado pelo `video-down.sh`)
- `web-ext` para assinar a extensão (`pnpm add --global web-ext`)
- Arch Linux / qualquer distro Linux com `bash`

---

## Instalação

### 1. Clone o repositório

```bash
git clone https://github.com/sistematico/tab-exporter.git
cd tab-exporter
```

### 2. Gere as credenciais da AMO

Acesse [addons.mozilla.org/developers/addon/api/key](https://addons.mozilla.org/en-US/developers/addon/api/key/) e gere um par **JWT issuer / JWT secret**.

Exporte as variáveis antes de rodar o instalador:

```bash
export AMO_JWT_ISSUER="user:xxxx:xxx"
export AMO_JWT_SECRET="xxxxxxxxxxxxxxxxxxxxxxxx"
```

> Para não precisar exportar toda vez, adicione ao seu `~/.bashrc` ou `~/.zshrc`.

### 3. Instale o web-ext

```bash
pnpm add --global web-ext
```

### 4. Execute o instalador

```bash
cd native-host
chmod +x install.sh
./install.sh
```

O script vai:

| Passo | O que faz                                                                    |
| ----- | ---------------------------------------------------------------------------- |
| 1     | Instala `tab_exporter.py` e `url-detector.sh` em `~/.local/bin/`             |
| 2     | Instala o manifest do native host em `~/.mozilla/native-messaging-hosts/`    |
| 3     | Instala `video-down.sh` em `~/.local/bin/` (se ainda não existir)            |
| 4     | Remove restos da versão antiga (ff-url-hook)                                 |
| 5     | Assina a extensão via AMO com `--channel=unlisted` e gera o `.xpi` em `dist/`|

> Se `~/.local/bin/video-down.sh` já existir (ex: symlink dos seus dotfiles), o instalador **não** sobrescreve.

### 5. Instale a extensão no Firefox

```
about:addons → ⚙ (ícone de engrenagem) → Instalar extensão de arquivo
```

Selecione o `.xpi` gerado em `dist/`.

---

## Assinatura manual (sem o instalador)

Caso prefira assinar separadamente:

```bash
# Empacotar
web-ext build --source-dir extension --artifacts-dir dist

# Assinar (self-distributed, sem revisão manual)
web-ext sign \
  --source-dir extension \
  --artifacts-dir dist \
  --api-key=$AMO_JWT_ISSUER \
  --api-secret=$AMO_JWT_SECRET \
  --channel=unlisted
```

O `.xpi` assinado será gerado em `dist/`.

---

## Carregamento temporário (sem assinar)

Para testes rápidos, sem precisar de credenciais AMO:

```
about:debugging → Este Firefox → Carregar extensão temporária
```

Selecione `extension/manifest.json`.

> A extensão temporária é removida ao fechar o Firefox.

---

## Logs

Todos os logs ficam em `~/.vdown/logs/`:

| Arquivo            | Conteúdo                             |
| ------------------ | ------------------------------------ |
| `native-host.log`  | Mensagens recebidas do Firefox       |
| `url-detector.log` | URLs checadas, matches e skips       |
| `downloads.log`    | Downloads concluídos pelo video-down |
| `error.log`        | Erros do yt-dlp                      |

Para monitorar em tempo real:

```bash
tail -f ~/.vdown/logs/url-detector.log
```

---

## Personalização

### Adicionar novos domínios ao detector

Edite `url-detector.sh` e adicione uma nova função `is_*_video()` seguindo o mesmo padrão, depois chame-a no `main()`:

```bash
is_vimeo_video() {
    local url="$1"
    [[ "$url" =~ vimeo\.com/[0-9]+ ]] && return 0
    return 1
}
```

### Trocar o script de destino

A variável `VIDEO_DOWN` no topo do `url-detector.sh` define o binário chamado:

```bash
VIDEO_DOWN="${HOME}/.local/bin/video-down.sh"
```

Aponte para qualquer script que aceite uma URL como `$1`.

---

## Publicar na Mozilla Add-ons (AMO)

> Se quiser distribuir publicamente, além do uso pessoal.

### Diferença entre os modos de distribuição

| Modo                | Descrição                                                                        |
| ------------------- | -------------------------------------------------------------------------------- |
| **Nesse site**      | Listado publicamente na AMO. Passa por revisão manual (pode levar dias/semanas). |
| **Faça você mesmo** | Não listado. Assinado automaticamente sem revisão. Você distribui o `.xpi`.      |

Para uso pessoal ou distribuição própria, escolha **"Faça você mesmo"** — é o que o `install.sh` faz via `--channel=unlisted`.

### Atualizar uma versão já publicada

A AMO identifica o add-on pelo **ID gecko** (`tab-exporter@sistematico`), não pelo nome.

O jeito mais fácil é usar o script de release na raiz do repositório, que bumpa a versão no `manifest.json` e assina na AMO em um passo só:

```bash
./release.sh            # bump patch  (2.0.1 → 2.0.2)
./release.sh minor      # bump minor  (2.0.1 → 2.1.0)
./release.sh major      # bump major  (2.0.1 → 3.0.0)
./release.sh 2.5.0      # versão explícita
./release.sh --no-bump  # assina a versão atual do manifest.json
```

Requer `web-ext` e as variáveis `AMO_JWT_ISSUER` / `AMO_JWT_SECRET` exportadas. Ao final, o `.xpi` assinado estará em `dist/` — reinstale no Firefox (`about:addons` → ⚙ → Instalar extensão de arquivo); ele substitui a versão anterior mantendo as configurações. Depois, commite o bump:

```bash
git add extension/manifest.json && git commit -m "chore: release vX.Y.Z"
```

Manualmente, o processo equivalente é:

1. Incrementar o `version` no `extension/manifest.json` — a AMO rejeita versão **igual ou menor** à última enviada (o erro `"This upload has already been submitted."` significa que aquele pacote/versão já foi enviado; bumpe a versão e assine de novo).
2. Assinar com o mesmo comando da primeira vez:

```bash
web-ext sign \
  --source-dir extension \
  --artifacts-dir dist \
  --api-key=$AMO_JWT_ISSUER \
  --api-secret=$AMO_JWT_SECRET \
  --channel=unlisted
```

A AMO reconhece o ID, registra a nova versão no Developer Hub e devolve o novo `.xpi` assinado. Alternativa sem CLI: [Developer Hub](https://addons.mozilla.org/en-US/developers/) → seu add-on → **Upload New Version**.

> Não é preciso rodar `web-ext build` antes — o `sign` já empacota a partir de `--source-dir`.

> **Nota:** no canal `unlisted` o Firefox não atualiza sozinho — auto-update exigiria hospedar um `update_url` com manifest de updates. No canal `listed` (loja pública) o Firefox atualiza automaticamente, mas cada versão passa por revisão da Mozilla.

> **Nota sobre o rename:** como o ID mudou de `ff-url-hook@sistematico` para `tab-exporter@sistematico`, a AMO trata esta extensão como um add-on **novo** — a primeira assinatura cria uma entrada nova no Developer Hub, sem relação com o ff-url-hook antigo.

### Declaração de coleta de dados (`data_collection_permissions`)

Desde novembro de 2025, a Mozilla exige que toda nova extensão declare explicitamente sua política de coleta de dados no `manifest.json`. Esta extensão não coleta nem transmite nenhum dado, o que já está declarado:

```json
"browser_specific_settings": {
  "gecko": {
    "id": "tab-exporter@sistematico",
    "strict_min_version": "140.0",
    "data_collection_permissions": {
      "required": ["none"]
    }
  }
}
```

---

## Licença

[Creative Commons Attribution 4.0 International](http://creativecommons.org/licenses/by/4.0/)

---

## Autor

**Lucas Saliés Brum** — [@sistematico](https://github.com/sistematico) — <lucas@archlinux.com.br>
