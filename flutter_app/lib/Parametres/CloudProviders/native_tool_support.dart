import 'dart:convert';

import '../../mcp/mcp_client.dart';

/// Outils natifs (function calling) pour fournisseurs cloud OpenAI-compatibles.
///
/// Transforme une liste d'outils MCP en schéma `tools` OpenAI et parse les
/// `tool_calls` d'une réponse. Utilisé uniquement quand
/// `ProviderCapabilities.nativeTools` est vrai.
class NativeToolSupport {
  /// Construit le tableau `tools` OpenAI à partir des outils MCP.
  static List<Map<String, dynamic>> buildToolsPayload(List<McpTool> tools) {
    return tools.map((t) {
      return {
        'type': 'function',
        'function': {
          'name': t.name,
          'description': t.description,
          'parameters': t.inputSchema.isEmpty
              ? {'type': 'object', 'properties': {}}
              : t.inputSchema,
        },
      };
    }).toList();
  }

  /// Extrait les appels d'outils natifs d'un message assistant.
  ///
  /// Retourne une liste de couples (nom, arguments) ; les arguments sont
  /// parsés depuis la chaîne JSON renvoyée par le fournisseur.
  static List<({String name, Map<String, dynamic> args})> parseToolCalls(
    Map<String, dynamic> message,
  ) {
    final raw = message['tool_calls'];
    if (raw is! List) return const [];
    final result = <({String name, Map<String, dynamic> args})>[];
    for (final c in raw.whereType<Map>()) {
      final fn = c['function'];
      if (fn is! Map) continue;
      final name = fn['name']?.toString() ?? '';
      if (name.isEmpty) continue;
      var args = <String, dynamic>{};
      final argStr = fn['arguments'];
      if (argStr is String && argStr.trim().isNotEmpty) {
        try {
          final decoded = jsonDecode(argStr);
          if (decoded is Map) args = decoded.cast<String, dynamic>();
        } catch (_) {}
      } else if (argStr is Map) {
        args = argStr.cast<String, dynamic>();
      }
      result.add((name: name, args: args));
    }
    return result;
  }
}