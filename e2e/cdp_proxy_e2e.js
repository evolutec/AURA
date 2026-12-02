// E2E CDP proxy — backend CDP factice + proxy (miroir de lib/chat/cdp_proxy.dart).
//
// Sans dépendance : utilise le WebSocket natif de Node (>=21) côté client et un
// serveur WebSocket minimal (handshake + écho de frames) côté backend. Le proxy
// relaie /json via HTTP (avec réécriture) et le tunnel WebSocket en brut.
//
// Valide :
//   1. /json/version sans jeton -> 403
//   2. /json/version avec jeton -> 200 + port réécrit + token dans webSocketDebuggerUrl
//   3. WebSocket à travers le proxy (jeton en query) -> écho
//   4. WebSocket sans jeton -> rejeté
//
// Lancer : node e2e/cdp_proxy_e2e.js

const http = require('http');
const net = require('net');
const crypto = require('crypto');

const WS_GUID = '258EAFA5-E914-47DA-95CA-C5AB0DC85B11';
const wsAccept = (key) =>
  crypto.createHash('sha1').update(key + WS_GUID).digest('base64');

function encodeFrame(str, opcode = 0x1) {
  const payload = Buffer.from(str);
  const len = payload.length;
  let header;
  if (len < 126) {
    header = Buffer.from([0x80 | opcode, len]);
  } else if (len < 65536) {
    header = Buffer.alloc(4);
    header[0] = 0x80 | opcode;
    header[1] = 126;
    header.writeUInt16BE(len, 2);
  } else {
    header = Buffer.alloc(10);
    header[0] = 0x80 | opcode;
    header[1] = 127;
    header.writeBigUInt64BE(BigInt(len), 2);
  }
  return Buffer.concat([header, payload]);
}

function parseFrame(buf) {
  if (buf.length < 2) return null;
  const opcode = buf[0] & 0x0f;
  const masked = (buf[1] & 0x80) !== 0;
  let len = buf[1] & 0x7f;
  let offset = 2;
  if (len === 126) {
    if (buf.length < 4) return null;
    len = buf.readUInt16BE(2);
    offset = 4;
  } else if (len === 127) {
    if (buf.length < 10) return null;
    len = Number(buf.readBigUInt64BE(2));
    offset = 10;
  }
  let mask = null;
  if (masked) {
    if (buf.length < offset + 4) return null;
    mask = buf.subarray(offset, offset + 4);
    offset += 4;
  }
  if (buf.length < offset + len) return null;
  let payload = buf.subarray(offset, offset + len);
  if (masked) {
    payload = Buffer.from(payload);
    for (let i = 0; i < payload.length; i++) payload[i] ^= mask[i % 4];
  }
  return { opcode, payload, rest: buf.subarray(offset + len) };
}

function startFakeBackend() {
  return new Promise((resolve) => {
    const server = http.createServer((req, res) => {
      if (req.url.startsWith('/json/version')) {
        const body = JSON.stringify({
          webSocketDebuggerUrl: `ws://127.0.0.1:${server.address().port}/devtools/browser/abc`,
        });
        res.writeHead(200, { 'Content-Type': 'application/json' });
        res.end(body);
        return;
      }
      res.writeHead(200, { 'Content-Type': 'application/json' });
      res.end('{}');
    });
    server.on('upgrade', (req, socket, head) => {
      const key = req.headers['sec-websocket-key'];
      if (!key) return socket.destroy();
      socket.write(
        'HTTP/1.1 101 Switching Protocols\r\n' +
          'Upgrade: websocket\r\n' +
          'Connection: Upgrade\r\n' +
          `Sec-WebSocket-Accept: ${wsAccept(key)}\r\n\r\n`,
      );
      let buf = Buffer.from(head || []);
      socket.on('data', (d) => {
        buf = Buffer.concat([buf, d]);
        for (;;) {
          const f = parseFrame(buf);
          if (!f) break;
          buf = f.rest;
          if (f.opcode === 0x1) socket.write(encodeFrame(f.payload.toString()));
          else if (f.opcode === 0x8) return socket.end();
          else if (f.opcode === 0x9) socket.write(encodeFrame('', 0xa));
        }
      });
      socket.on('error', () => socket.destroy());
    });
    server.listen(0, '127.0.0.1', () =>
      resolve({ port: server.address().port, close: () => new Promise((r) => server.close(r)) }));
  });
}

function startProxy(backendPort) {
  return new Promise((resolve) => {
    const token = 'tok_' + crypto.randomBytes(16).toString('hex');
    const ok = (req) => {
      const q = new URL(req.url, 'http://x').searchParams;
      return q.get('token') === token || req.headers['x-aura-token'] === token;
    };
    const server = http.createServer((req, res) => {
      if (!ok(req)) {
        res.writeHead(403);
        res.end('Forbidden');
        return;
      }
      http.get(`http://127.0.0.1:${backendPort}${req.url}`, (up) => {
        let data = '';
        up.on('data', (d) => (data += d));
        up.on('end', () => {
          const proxyPort = server.address().port;
          let out = data.split(`127.0.0.1:${backendPort}`).join(`127.0.0.1:${proxyPort}`);
          out = out.replace(
            /(webSocketDebuggerUrl"\s*:\s*")([^"]+)(")/,
            (m, a, u, b) => a + u + (u.includes('?') ? '&' : '?') + `token=${token}` + b,
          );
          res.writeHead(up.statusCode || 200, { 'Content-Type': 'application/json' });
          res.end(out);
        });
      });
    });
    server.on('upgrade', (req, socket, head) => {
      if (!ok(req)) {
        socket.write('HTTP/1.1 403 Forbidden\r\nConnection: close\r\n\r\n');
        socket.destroy();
        return;
      }
      const bs = net.connect(backendPort, '127.0.0.1', () => {
        const lines = [`${req.method} ${req.url} HTTP/1.1`];
        for (const [k, v] of Object.entries(req.headers)) lines.push(`${k}: ${v}`);
        bs.write(lines.join('\r\n') + '\r\n\r\n');
        if (head && head.length) bs.write(head);
      });
      socket.pipe(bs);
      bs.pipe(socket);
      socket.on('error', () => bs.destroy());
      bs.on('error', () => socket.destroy());
    });
    server.listen(0, '127.0.0.1', () =>
      resolve({ port: server.address().port, token, close: () => new Promise((r) => server.close(r)) }));
  });
}

function httpGet(url, headers) {
  return new Promise((resolve, reject) => {
    const req = http.get(url, { headers }, (res) => {
      let data = '';
      res.on('data', (d) => (data += d));
      res.on('end', () => resolve({ status: res.statusCode, body: data }));
    });
    req.on('error', reject);
  });
}

function wsEcho(url, msg) {
  return new Promise((resolve, reject) => {
    const ws = new WebSocket(url);
    const t = setTimeout(() => reject(new Error('timeout ws')), 5000);
    ws.addEventListener('open', () => ws.send(msg));
    ws.addEventListener('message', (ev) => {
      clearTimeout(t);
      ws.close();
      resolve(String(ev.data));
    });
    ws.addEventListener('error', (e) => {
      clearTimeout(t);
      reject(new Error('ws error: ' + (e.message || 'unknown')));
    });
  });
}

function wsRejected(url) {
  return new Promise((resolve) => {
    const ws = new WebSocket(url);
    const t = setTimeout(() => resolve(true), 5000);
    ws.addEventListener('open', () => {
      clearTimeout(t);
      resolve(false);
    });
    ws.addEventListener('error', () => {
      clearTimeout(t);
      resolve(true);
    });
  });
}

(async () => {
  if (typeof WebSocket === 'undefined') {
    console.error('WebSocket natif indisponible (Node >= 21 requis)');
    process.exit(2);
  }
  const backend = await startFakeBackend();
  const proxy = await startProxy(backend.port);
  const endpoint = `http://127.0.0.1:${proxy.port}`;
  const wsBase = `ws://127.0.0.1:${proxy.port}/devtools/browser/abc`;
  let failed = 0;
  const check = (name, cond) => {
    console.log(`${cond ? 'PASS' : 'FAIL'} - ${name}`);
    if (!cond) failed++;
  };

  try {
    const denied = await httpGet(`${endpoint}/json/version`);
    check('403 sans jeton', denied.status === 403);

    const okRes = await httpGet(`${endpoint}/json/version`, { 'X-Aura-Token': proxy.token });
    check('200 avec jeton', okRes.status === 200);
    check('port réécrit', okRes.body.includes(`127.0.0.1:${proxy.port}`));
    check('token dans ws url', okRes.body.includes(`token=${proxy.token}`));

    const echo = await wsEcho(`${wsBase}?token=${proxy.token}`, 'ping');
    check('écho WebSocket avec jeton', echo === 'ping');

    const rejected = await wsRejected(wsBase);
    check('WebSocket rejeté sans jeton', rejected);
  } catch (e) {
    console.error('ERREUR:', e.message);
    failed++;
  } finally {
    await proxy.close();
    await backend.close();
  }

  console.log(failed === 0 ? '\nE2E OK' : `\nE2E ÉCHEC (${failed})`);
  process.exit(failed === 0 ? 0 : 1);
})();