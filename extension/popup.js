/**
 * tab-exporter — popup.js
 *
 * Lê e grava as duas opções em browser.storage.local.
 * O background.js observa storage.onChanged e aplica na hora.
 */

const DEFAULTS = {
  autoCopy: true,
  autoDownload: true,
};

const checkboxes = {
  autoCopy: document.getElementById("autoCopy"),
  autoDownload: document.getElementById("autoDownload"),
};

browser.storage.local.get(DEFAULTS).then((settings) => {
  for (const [key, box] of Object.entries(checkboxes)) {
    box.checked = settings[key];
    box.addEventListener("change", () => {
      browser.storage.local.set({ [key]: box.checked });
    });
  }
});
