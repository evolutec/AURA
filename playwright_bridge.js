let chromium = null;
let loadError = null;

try {
  ({ chromium } = require('playwright'));
} catch (e) {
  loadError = String(e && e.message ? e.message : e);
}

const readline = require('readline');

let browser = null;
let page = null;

function send(msg) {
  process.stdout.write(JSON.stringify(msg) + '\n');
}

function fail(id, msg) {
  send({ id, ok: false, error: msg });
}

async function ensureBrowser() {
  if (browser) return browser;
  const opts = { headless: false };
  try {
    browser = await chromium.launch({ ...opts, channel: 'msedge' });
  } catch (_) {
    browser = await chromium.launch(opts);
  }
  return browser;
}

function samePage(cur, want) {
  if (!want) return true;
  if (!cur || cur === 'about:blank') return false;
  try {
    const c = new URL(cur);
    const w = new URL(want);
    return (
      c.origin === w.origin &&
      c.pathname.replace(/\/$/, '') === w.pathname.replace(/\/$/, '')
    );
  } catch (_) {
    return cur.startsWith(want);
  }
}

async function getPage(ensureUrl) {
  await ensureBrowser();
  if (!page || page.isClosed()) {
    const ctx = browser.contexts()[0] || (await browser.newContext());
    const pages = ctx.pages();
    page = pages.length > 0 ? pages[0] : await ctx.newPage();
  }
  if (!samePage(page.url(), ensureUrl)) {
    await page.goto(ensureUrl, { timeout: 20000, waitUntil: 'domcontentloaded' });
  }
  return page;
}

const rl = readline.createInterface({ input: process.stdin });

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
  const work = handle(id, action, args).then(
    (res) => {
      if (res && res.error) return fail(id, res.error);
      send({ id, ok: true, result: res.result !== undefined ? res.result : res });
    },
    (err) => fail(id, String(err && err.message ? err.message : err)),
  );
  const guard = new Promise((resolve) => {
    const t = setTimeout(() => {
      fail(id, 'action_timeout: ' + action);
      resolve();
    }, 25000);
    work.finally(() => {
      clearTimeout(t);
      resolve();
    });
  });
  return Promise.race([work, guard]);
}

async function handle(id, action, args) {
  switch (action) {
    case 'launch': {
      await ensureBrowser();
      if (!page || page.isClosed()) page = await browser.newPage();
      return { result: 'launched' };
    }
    case 'close': {
      if (browser) {
        await browser.close();
        browser = null;
        page = null;
      }
      return { result: 'closed' };
    }
    case 'navigate': {
      const p = await getPage();
      await p.goto(args.url, {
        timeout: args.timeout || 30000,
        waitUntil: 'domcontentloaded',
      });
      return { result: { url: p.url(), title: await p.title() } };
    }
    case 'observe': {
      const p = await getPage(args.url);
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
      const p = await getPage(args.url);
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
      const p = await getPage(args.url);
      await p.locator(args.selector || '#q').fill(args.text);
      return { result: { filled: args.selector || '#q' } };
    }
    case 'evaluate': {
      const p = await getPage(args.url);
      const res = await p.evaluate(args.script);
      return { result: String(res) };
    }
    case 'screenshot': {
      const p = await getPage(args.url);
      const buf = await p.screenshot({ fullPage: args.fullPage === 'true' });
      return { result: { base64: buf.toString('base64') } };
    }
    case 'wait_for': {
      const p = await getPage(args.url);
      await p.waitForTimeout(Number(args.ms) || 1000);
      return { result: 'ok' };
    }
    case 'url': {
      const p = await getPage(args.url);
      return { result: { url: p.url(), title: await p.title() } };
    }
    default:
      return { error: `unknown_action:${action}` };
  }
}

process.on('SIGTERM', async () => {
  if (browser) await browser.close();
  process.exit(0);
});

send({ status: 'ready', error: loadError });