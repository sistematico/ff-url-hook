# ff-url-hook

# ff-url-hook

Extensão para Firefox que detecta URLs do YouTube, Pornhub, XVideos e XHamster automaticamente (ao navegar ou trocar de aba) e as envia para um script local via [Native Messaging](https://developer.mozilla.org/en-US/docs/Mozilla/Add-ons/WebExtensions/Native_messaging), sem nenhum clique.

Desenvolvida para integrar com o [video-down](https://github.com/sistematico/video-down), mas pode ser adaptada para qualquer script externo.

---

## Como funciona

```
Firefox (tabs.onUpdated / onActivated)
    └─→ background.js
            └─→ Native Messaging Host (ff_url_hook.py)
                    └─→ url-detector.sh   ← checa critérios
                            └─→ video-down <url>
```

O `background.js` escuta mudanças de URL nas abas ativas. Quando uma URL nova é detectada, ela é enviada ao native host via protocolo Native Messaging (stdin/stdout com prefixo de 4 bytes). O `url-detector.sh` filtra vídeos individuais dos sites suportados e repassa para o `video-down`.

### Padrões de URL detectados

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
ff-url-hook/
├── extension/
│   ├── manifest.json
│   └── background.js
└── native-host/
    ├── ff_url_hook.py      ← bridge Native Messaging
    ├── ff_url_hook.json    ← manifest do host
    ├── url-detector.sh     ← filtra e despacha
    └── install.sh          ← instalador
```

---

## Requisitos

- Firefox 140+
- Python 3.6+
- [`video-down`](https://github.com/sistematico/video-down) instalado em `~/.local/bin/video-down`
- `web-ext` para assinar a extensão (`pnpm add --global web-ext`)
- Arch Linux / qualquer distro Linux com `bash`

---

## Instalação

### 1. Clone o repositório

```bash
git clone https://github.com/sistematico/ff-url-hook.git
cd ff-url-hook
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

| Passo | O que faz                                                                 |
| ----- | ------------------------------------------------------------------------- |
| 1     | Instala `ff_url_hook.py` e `url-detector.sh` em `~/.local/bin/`           |
| 2     | Instala o manifest do native host em `~/.mozilla/native-messaging-hosts/` |
| 3     | Assina a extensão via AMO com `--channel=unlisted`                        |
| 4     | Gera `dist/ff_url_hook-1.0.0.xpi` assinado                                |

### 5. Certifique-se que o video-down está disponível

```bash
install -Dm755 /caminho/do/video-down ~/.local/bin/video-down
```

### 6. Instale a extensão no Firefox

```
about:addons → ⚙ (ícone de engrenagem) → Instalar extensão de arquivo
```

Selecione o arquivo `dist/ff_url_hook-1.0.0.xpi`.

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
VIDEO_DOWN="${HOME}/.local/bin/video-down"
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

### Submeter pelo site da AMO

1. Acesse [addons.mozilla.org/developers](https://addons.mozilla.org/en-US/developers/)
2. Clique em **Submit a New Add-on**
3. Escolha **"Faça você mesmo"** para distribuição própria
4. Faça upload do `.zip` gerado por `web-ext build`
5. Baixe o `.xpi` assinado do Developer Hub
6. Instale no Firefox via `about:addons`

### Declaração de coleta de dados (`data_collection_permissions`)

Desde novembro de 2025, a Mozilla exige que toda nova extensão declare explicitamente sua política de coleta de dados no `manifest.json`. Esta extensão não coleta nem transmite nenhum dado, o que já está declarado:

```json
"browser_specific_settings": {
  "gecko": {
    "id": "ff-url-hook@sistematico",
    "strict_min_version": "140.0",
    "data_collection_permissions": {
      "required": ["none"]
    }
  }
}
```

Sem essa declaração, o envio para a AMO é rejeitado com o erro:

```
The "data_collection_permissions" property is missing
```

---

## Licença

[Creative Commons Attribution 4.0 International](http://creativecommons.org/licenses/by/4.0/)

---

## Autor

**Lucas Saliés Brum** — [@sistematico](https://github.com/sistematico) — <lucas@archlinux.com.br>
