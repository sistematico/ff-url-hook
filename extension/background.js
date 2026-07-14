/**
 * tab-exporter — background.js
 *
 * Duas funções independentes, controladas pelo popup (browser.storage.local):
 *
 *   autoCopy     → copia a URL da aba atual para a área de transferência
 *                  (em navegação E ao trocar de aba)
 *   autoDownload → envia a URL ao native host (tab_exporter.py →
 *                  url-detector.sh → video-down.sh)
 *                  SOMENTE em navegação real (tabs.onUpdated com URL nova).
 *                  Trocar de aba, ou sair e voltar para a mesma aba,
 *                  NUNCA dispara download.
 */

const HOST = "tab_exporter";

const DEFAULTS = {
  autoCopy: true,
  autoDownload: true,
};

let settings = { ...DEFAULTS };

// Carrega configurações salvas e acompanha mudanças feitas pelo popup
browser.storage.local.get(DEFAULTS).then((stored) => {
  settings = stored;
});

browser.storage.onChanged.addListener((changes, area) => {
  if (area !== "local") return;
  for (const [key, { newValue }] of Object.entries(changes)) {
    settings[key] = newValue;
  }
});

// Ignora URLs internas do browser
function isWebUrl(url) {
  return url && !url.startsWith("about:") && !url.startsWith("moz-extension:");
}

// Última URL copiada (evita reescrever o clipboard ao voltar para a mesma aba)
let lastCopied = null;

function copyUrl(url) {
  if (!settings.autoCopy || !isWebUrl(url) || lastCopied === url) {
    return;
  }
  lastCopied = url;
  navigator.clipboard.writeText(url).catch((err) => {
    console.error("[tab-exporter] clipboard error:", err);
  });
}

// Última URL enviada para download, por aba (evita duplicatas em
// redirects/eventos repetidos do mesmo carregamento)
const lastDownloaded = new Map();

function downloadUrl(tabId, url) {
  if (!settings.autoDownload || !isWebUrl(url)) {
    return;
  }
  if (lastDownloaded.get(tabId) === url) {
    return;
  }
  lastDownloaded.set(tabId, url);

  browser.runtime.sendNativeMessage(HOST, { url }).catch((err) => {
    console.error("[tab-exporter] native message error:", err);
  });
}

// Navegação real na aba ativa: copia e baixa
browser.tabs.onUpdated.addListener((tabId, changeInfo, tab) => {
  if (changeInfo.url && tab.active) {
    copyUrl(changeInfo.url);
    downloadUrl(tabId, changeInfo.url);
  }
});

// Troca de aba: só copia a URL — download nunca dispara aqui
browser.tabs.onActivated.addListener(async ({ tabId }) => {
  try {
    const tab = await browser.tabs.get(tabId);
    if (tab.url) {
      copyUrl(tab.url);
    }
  } catch (_) {}
});

// Limpa entradas antigas quando a aba é fechada
browser.tabs.onRemoved.addListener((tabId) => {
  lastDownloaded.delete(tabId);
});
