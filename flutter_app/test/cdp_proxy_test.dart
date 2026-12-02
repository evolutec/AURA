import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:aura_app/chat/cdp_proxy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('CdpProxy: jeton requis, réécriture JSON et relais WebSocket', () async {
    // Backend CDP factice.
    final backend = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final backendPort = backend.port;
    backend.listen((req) async {
      if (req.uri.path == '/json/version') {
        final body = jsonEncode({
          'webSocketDebuggerUrl':
              'ws://127.0.0.1:$backendPort/devtools/browser/abc',
        });
        req.response.headers.contentType = ContentType.json;
        req.response.write(body);
        await req.response.close();
        return;
      }
      // Upgrade WebSocket : écho.
      final ws = await WebSocketTransformer.upgrade(req);
      ws.listen((m) => ws.add(m), onDone: () => ws.close());
    });

    final proxy = CdpProxy(backendPort);
    await proxy.start();
    addTearDown(() async {
      await proxy.stop();
      await backend.close(force: true);
    });

    // 1) Sans jeton -> 403.
    final denied = await HttpClient().getUrl(
      Uri.parse('${proxy.endpoint}/json/version'),
    );
    final deniedRes = await denied.close();
    expect(deniedRes.statusCode, HttpStatus.forbidden);

    // 2) Avec jeton -> 200 + port réécrit + token présent.
    final okReq = await HttpClient().getUrl(
      Uri.parse('${proxy.endpoint}/json/version'),
    );
    okReq.headers.set('X-Aura-Token', proxy.token);
    final okRes = await okReq.close();
    final okBody = await okRes.transform(utf8.decoder).join();
    expect(okRes.statusCode, HttpStatus.ok);
    expect(okBody, contains('127.0.0.1:${proxy.port}'));
    expect(okBody, contains('token=${proxy.token}'));

    // 3) WebSocket à travers le proxy : écho.
    final client = await WebSocket.connect(
      'ws://127.0.0.1:${proxy.port}/devtools/browser/abc',
      headers: {'X-Aura-Token': proxy.token},
    );
    client.add('ping');
    final echo = await client.first.timeout(const Duration(seconds: 5));
    expect(echo, 'ping');
    await client.close();
  });
}