// E2E réel de l'outil tool_browser_playwright.
//
// Nécessite : app AURA lancée (WebView2 + dock), Node + Playwright installés.
// Fournir l'URL du proxy CDP authentifié de l'app via AURA_CDP_URL et le jeton
// via AURA_CDP_TOKEN (visibles dans les logs / l'UI d'activation du débogage).
//
// Lancer : node e2e/playwright_tool_e2e.js
//   AURA_CDP_URL=http://127.0.0.1:<port> AURA_CDP_TOKEN=<jeton>

const { chromium } = require('playwright');

(async () => {
  const url = process.env.AURA_CDP_URL;
  const token = process.env.AURA_CDP_TOKEN;
  if (!url || !token) {
    console.error(
      'AURA_CDP_URL et AURA_CDP_TOKEN requis (app lancée + débogage activé).',
    );
    process.exit(2);
  }
  const browser = await chromium.connectOverCDP(url, {
    timeout: 15000,
    headers: { 'X-Aura-Token': token },
  });
  try {
    let page = null;
    for (const ctx of browser.contexts()) {
      for (const p of ctx.pages()) {
        if (!p.isClosed()) {
          page = p;
          break;
        }
      }
      if (page) break;
    }
    if (!page) throw new Error('Aucune page WebView dans le dock');
    const title = await page.title();
    const urlNow = page.url();
    const text = (await page.evaluate(() => document.body?.innerText || ''))
      .replace(/\s+/g, ' ')
      .slice(0, 200);
    console.log('PASS - connexion CDP authentifiée');
    console.log(`  titre=${title}`);
    console.log(`  url=${urlNow}`);
    console.log(`  texte=${text}`);
    console.log('\nE2E OK');
  } catch (e) {
    console.error('FAIL -', e.message);
    process.exit(1);
  } finally {
    await browser.close();
  }
})();