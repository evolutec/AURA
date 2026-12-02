import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Outil exposé par un serveur MCP.
class McpTool {
  final String name;
  final String description;
  final Map<String, dynamic> inputSchema;
  const McpTool({
    required this.name,
    required this.description,
    this.inputSchema = const {},
  });
}

/// Résultat structuré d'un appel d'outil MCP.
///
/// Distingue explicitement succès et erreur : une erreur n'est jamais
/// présentée comme un succès (le runtime peut la propager au modèle).
class McpResult {
  final bool ok;
  final String content;
  final String? error;
  final bool isError;

  const McpResult({
    required this.ok,
    this.content = '',
    this.error,
    this.isError = false,
  });

  const McpResult.success(String text)
      : ok = true,
        content = text,
        error = null,
        isError = false;

  const McpResult.failure(String message)
      : ok = false,
        content = '',
        error = message,
        isError = true;
}

/// Client MCP minimal (JSON-RPC 2.0 sur stdio).
/// Supporte initialize, tools/list, tools/call, et l'annulation.
class McpClient {
  final String command;
  final List<String> args;
  final Map<String, String> env;

  Process? _proc;
  StreamSubscription? _stdoutSub;
  final _responses = <int, Completer<Map<String, dynamic>>>{};
  int _nextId = 1;
  bool _ready = false;
  bool _cancelled = false;
  String? _lastError;

  McpClient({required this.command, this.args = const [], this.env = const {}});

  bool get isReady => _ready;
  String? get lastError => _lastError;

  Future<void> start({Duration timeout = const Duration(seconds: 20)}) async {
    _cancelled = false;
    _lastError = null;
    try {
      _proc = await Process.start(
        command,
        args,
        runInShell: true,
        environment: {...Platform.environment, ...env},
      );
    } on ProcessException catch (e) {
      _lastError = 'Processus MCP introuvable: $command (${e.message})';
      throw StateError(_lastError!);
    }
    _stdoutSub = _proc!.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(_onLine, onDone: _onProcDone);

    try {
      await _request('initialize', {
        'protocolVersion': '2024-11-05',
        'capabilities': {},
        'clientInfo': {'name': 'Aura', 'version': '1.0'},
      }, timeout: timeout);
      _notify('notifications/initialized', {});
      _ready = true;
    } catch (e) {
      _lastError = 'Initialisation MCP échouée: $e';
      await dispose();
      throw StateError(_lastError!);
    }
  }

  void _onProcDone() {
    if (!_ready) return;
    _ready = false;
    _lastError ??= 'Le serveur MCP a quitté inopinément';
    for (final c in _responses.values) {
      if (!c.isCompleted) c.completeError(StateError(_lastError!));
    }
    _responses.clear();
  }

  void _onLine(String line) {
    final t = line.trim();
    if (t.isEmpty || !t.startsWith('{')) return;
    try {
      final msg = jsonDecode(t) as Map<String, dynamic>;
      final id = msg['id'];
      if (id is int && _responses.containsKey(id)) {
        _responses.remove(id)!.complete(msg);
      }
    } catch (_) {}
  }

  void _notify(String method, Map<String, dynamic> params) {
    final msg = {
      'jsonrpc': '2.0',
      'method': method,
      if (params.isNotEmpty) 'params': params,
    };
    _proc?.stdin.writeln(jsonEncode(msg));
  }

  Future<Map<String, dynamic>> _request(
    String method,
    Map<String, dynamic> params, {
    Duration timeout = const Duration(seconds: 20),
  }) async {
    if (_cancelled) throw StateError('Client MCP annulé');
    final id = _nextId++;
    final completer = Completer<Map<String, dynamic>>();
    _responses[id] = completer;
    final msg = {
      'jsonrpc': '2.0',
      'id': id,
      'method': method,
      'params': params,
    };
    _proc?.stdin.writeln(jsonEncode(msg));
    return completer.future.timeout(timeout, onTimeout: () {
      _responses.remove(id);
      throw TimeoutException('MCP $method timeout');
    });
  }

  /// Liste les outils exposés par le serveur.
  Future<List<McpTool>> listTools() async {
    final res = await _request('tools/list', {});
    if (res.containsKey('error')) {
      _lastError = 'tools/list: ${res['error']}';
      return [];
    }
    final tools = (res['result'] as Map?)?['tools'] as List?;
    if (tools == null) return [];
    return tools.whereType<Map>().map((t) {
      return McpTool(
        name: t['name']?.toString() ?? '',
        description: t['description']?.toString() ?? '',
        inputSchema:
            (t['inputSchema'] as Map?)?.cast<String, dynamic>() ?? const {},
      );
    }).toList();
  }

  /// Appelle un outil du serveur et renvoie un résultat structuré.
  Future<McpResult> callTool(
    String name,
    Map<String, dynamic> args,
  ) async {
    if (_cancelled) return const McpResult.failure('Client MCP annulé');
    if (!_ready) {
      return McpResult.failure('Serveur MCP non prêt: ${_lastError ?? 'inconnu'}');
    }
    Map<String, dynamic> res;
    try {
      res = await _request('tools/call', {
        'name': name,
        'arguments': args,
      }, timeout: const Duration(seconds: 60));
    } on TimeoutException {
      return const McpResult.failure('MCP tools/call: délai dépassé');
    } catch (e) {
      return McpResult.failure('MCP tools/call: $e');
    }
    if (res.containsKey('error')) {
      final err = res['error'];
      final message = err is Map
          ? (err['message']?.toString() ?? err.toString())
          : err.toString();
      return McpResult.failure('Erreur MCP: $message');
    }
    final result = res['result'] as Map?;
    final isError = result?['isError'] == true;
    final content = result?['content'] as List?;
    if (content == null) {
      return isError
          ? const McpResult.failure('Erreur MCP (sans détail)')
          : const McpResult.success('(ok)');
    }
    final buf = StringBuffer();
    for (final c in content.whereType<Map>()) {
      if (c['type'] == 'text') buf.writeln(c['text']?.toString() ?? '');
    }
    final text = buf.toString().trim();
    if (isError) {
      return McpResult.failure(text.isEmpty ? 'Erreur MCP' : text);
    }
    return McpResult.success(text.isEmpty ? '(ok)' : text);
  }

  /// Annule le client : tue le processus et complète les requêtes en attente.
  void cancel() {
    _cancelled = true;
    _ready = false;
    _lastError ??= 'Client MCP annulé';
    try {
      _proc?.kill();
    } catch (_) {}
    for (final c in _responses.values) {
      if (!c.isCompleted) c.completeError(StateError(_lastError!));
    }
    _responses.clear();
  }

  Future<void> dispose() async {
    _stdoutSub?.cancel();
    try {
      _proc?.kill();
    } catch (_) {}
    _ready = false;
    for (final c in _responses.values) {
      if (!c.isCompleted) c.completeError(StateError('Client MCP fermé'));
    }
    _responses.clear();
  }
}