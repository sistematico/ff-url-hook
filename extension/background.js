/**
 * ff-url-hook — background.js
 *
 * Escuta mudanças de URL nas abas ativas e envia para o native host,
 * que repassa para url-detector.sh → video-down.
 *
 * Só envia mensagem quando a URL realmente muda (evita spam em reloads
 * ou mudanças de foco sem troca de URL).
 */

const HOST = "ff_url_hook";

// Guarda a última URL enviada por aba para evitar duplicatas
const lastSent = new Map();

function sendUrl(tabId, url) {
  // Ignora URLs internas do browser
  if (!url || url.startsWith("about:") || url.startsWith("moz-extension:")) {
    return;
  }

  // Ignora se a URL não mudou desde o último envio nessa aba
  if (lastSent.get(tabId) === url) {
    return;
  }

  lastSent.set(tabId, url);

  browser.runtime.sendNativeMessage(HOST, { url }).catch((err) => {
    console.error("[ff-url-hook] native message error:", err);
  });
}

// Disparado quando a URL da aba muda (navegação, redirect, etc.)
browser.tabs.onUpdated.addListener((tabId, changeInfo, tab) => {
  // Só processa quando a URL foi atualizada e a aba está ativa
  if (changeInfo.url && tab.active) {
    sendUrl(tabId, changeInfo.url);
  }
});

// Disparado quando o usuário troca de aba
browser.tabs.onActivated.addListener(async ({ tabId }) => {
  try {
    const tab = await browser.tabs.get(tabId);
    if (tab.url) {
      sendUrl(tabId, tab.url);
    }
  } catch (_) {}
});

// Limpa entradas antigas quando a aba é fechada
browser.tabs.onRemoved.addListener((tabId) => {
  lastSent.delete(tabId);
});
