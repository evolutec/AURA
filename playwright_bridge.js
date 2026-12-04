let chromium = null;
let loadError = null;

try {
  ({ chromium } = require('playwright'));
} catch (e) {
  loadError = String(e && e.message ? e.message : e);
}

const readline = require('readline');

let browser = null;
let debugPort = null;
let debugToken = null;

function send(msg) {
  process.stdout.write(JSON.stringify(msg) + '\n');
}

function fail(id, msg) {
  send({ id, ok: false, error: msg });
}

async function getPage(args) {
  const port = Number(args.port);
  if (!Number.isInteger(port) || port < 1 || port > 65535 || !args.marker) {
    throw new Error('Session WebView2 ou port CDP manquant');
  }
  const token = args.token ? String(args.token) : '';
  const headers = token ? { 'X-Aura-Token': token } : undefined;
  const endpoint = token
    ? `http://127.0.0.1:${port}/?token=${encodeURIComponent(token)}`
    : `http://127.0.0.1:${port}`;
  if (!browser || !browser.isConnected() || debugPort !== port || debugToken !== token) {
    browser = await chromium.connectOverCDP(endpoint, {
      timeout: 10000,
      headers,
    });
    debugPort = port;
    debugToken = token;
  }
  for (const context of browser.contexts()) {
    for (const candidate of context.pages()) {
      try {
        const found = await candidate.evaluate((marker) => {
          if (globalThis[marker] !== true) return false;
          delete globalThis[marker];
          return true;
        }, args.marker);
        if (found) return candidate;
      } catch (error) {
        if (!candidate.isClosed() && !String(error).includes('Execution context was destroyed')) {
          throw error;
        }
      }
    }
  }
  throw new Error('La page du dock est introuvable ou a changé pendant la connexion');
}

const rl = readline.createInterface({ input: process.stdin });
rl.on('close', () => process.exit(0));

let chain = Promise.resolve();

rl.on('line', (line) => {
  if (!line.trim()) return;
  let req;
  try {
    req = JSON.parse(line);
  } catch (e) {
    return fail(null, 'invalid_json');
  }
  const { id, action, ...args } = req;
  if (loadError) {
    return fail(id, 'playwright_unavailable: ' + loadError);
  }
  chain = chain.then(() => runAction(id, action, args));
});

function runAction(id, action, args) {
  return handle(id, action, args).then(
    (res) => {
      if (res && res.error) return fail(id, res.error);
      send({ id, ok: true, result: res.result !== undefined ? res.result : res });
    },
    (err) => fail(id, String(err && err.message ? err.message : err)),
  );
}

async function gotoWithFallback(p, url, timeout) {
  const candidates = [url];
  try {
    const u = new URL(url);
    const labels = u.hostname.split('.');
    for (let n = labels.length - 1; n >= 2; n--) {
      const host = labels.slice(labels.length - n).join('.');
      if (host && host !== u.hostname) {
        u.hostname = host;
        candidates.push(u.toString());
      }
    }
  } catch (_) {}
  let lastErr = null;
  for (const candidate of candidates) {
    try {
      await p.goto(candidate, { timeout, waitUntil: 'domcontentloaded' });
      return { url: p.url(), title: await p.title() };
    } catch (e) {
      lastErr = e;
      const msg = String(e && e.message ? e.message : e);
      if (!/ERR_NAME_NOT_RESOLVED/.test(msg)) throw e;
    }
  }
  throw lastErr;
}

async function handle(id, action, args) {
  switch (action) {
    case 'navigate': {
      if (!args.url) return { error: 'url_required' };
      const p = await getPage(args);
      const res = await gotoWithFallback(
        p,
        args.url,
        args.timeout || 30000,
      );
      return { result: res };
    }
    case 'observe': {
      const p = await getPage(args);
      const summary = await p.evaluate(() => {
        const cssSel = (el) => {
          const al = el.getAttribute('aria-label');
          if (al) return `[aria-label="${al.replace(/"/g, '\\"')}"]`;
          if (el.id) return `#${el.id}`;
          const nm = el.getAttribute('name');
          if (nm) return `[name="${nm}"]`;
          const ph = el.getAttribute('placeholder');
          if (ph) return `[placeholder="${ph}"]`;
          return el.tagName.toLowerCase();
        };
        const els = [];
        const nodes = document.querySelectorAll(
          'a,button,input,textarea,select,[role=button],[role=link],[contenteditable=true]',
        );
        for (const el of nodes) {
          const label = (
            el.getAttribute('aria-label') ||
            el.getAttribute('placeholder') ||
            el.textContent ||
            el.value ||
            ''
          )
            .trim()
            .replace(/\s+/g, ' ');
          if (!label) continue;
          const r = el.getBoundingClientRect();
          if (r.width <= 0 || r.height <= 0) continue;
          els.push(`${el.tagName.toLowerCase()} "${label.slice(0, 50)}" -> ${cssSel(el)}`);
          if (els.length >= 25) break;
        }
        const text = (document.body ? document.body.innerText : '')
          .replace(/\s+/g, ' ')
          .slice(0, 800);
        return (
          `PAGE: ${document.title} | ${location.href}\n` +
          `TEXTE: ${text}\n` +
          `ÉLÉMENTS INTERACTIFS:\n- ` +
          els.join('\n- ')
        );
      });
      return { result: summary };
    }
    case 'click': {
      const p = await getPage(args);
      const target = args.selector || args.text;
      if (!target) return { error: 'selector_or_text_required' };
      const timeout = Number(args.timeout) || 12000;
      const candidates = [
        p.locator(target).first(),
        p.getByLabel(target, { exact: false }).first(),
        p.getByRole('button', { name: target, exact: false }).first(),
        p.getByText(target, { exact: false }).first(),
      ];
      let lastErr = null;
      for (const loc of candidates) {
        for (const force of [false, true]) {
          try {
            await loc.click({
              timeout: Math.max(1500, Math.floor(timeout / candidates.length)),
              force,
            });
            return { result: { clicked: target } };
          } catch (e) {
            lastErr = e;
          }
        }
      }
      let available = [];
      try {
        available = await p.evaluate(() => {
          const seen = new Set();
          const out = [];
          for (const el of document.querySelectorAll('button,a,[role=button],input[type=submit]')) {
            const t = (el.getAttribute('aria-label') || el.textContent || el.value || '').trim();
            if (t && !seen.has(t)) {
              seen.add(t);
              out.push(t.slice(0, 40));
            }
            if (out.length >= 15) break;
          }
          return out;
        });
      } catch (_) {}
      throw new Error(
        'click_failed: ' +
          (lastErr && lastErr.message ? lastErr.message.split('\n')[0] : String(lastErr)) +
          ' | url=' + p.url() +
          ' | available=' + JSON.stringify(available),
      );
    }
    case 'fill': {
      if (!args.selector || args.text == null) return { error: 'selector_and_text_required' };
      const p = await getPage(args);
      await p.locator(args.selector).fill(args.text);
      return { result: { filled: args.selector } };
    }
    case 'evaluate': {
      const p = await getPage(args);
      const res = await p.evaluate(args.script);
      return { result: String(res) };
    }
    case 'screenshot': {
      const p = await getPage(args);
      const buf = await p.screenshot({ fullPage: args.fullPage === 'true' });
      return { result: { base64: buf.toString('base64') } };
    }
    case 'wait_for': {
      const p = await getPage(args);
      await p.waitForTimeout(Number(args.ms) || 1000);
      return { result: 'ok' };
    }
    case 'url': {
      const p = await getPage(args);
      return { result: { url: p.url(), title: await p.title() } };
    }
    default:
      return { error: `unknown_action:${action}` };
  }
}

send({ status: 'ready', error: loadError });