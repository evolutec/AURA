import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../chat/chat_message.dart';
import '../logger.dart';
import '../services/database_service.dart';

class ChatController extends ChangeNotifier {
  final List<ChatMessage> messages = [];
  final List<ToolRun> toolDock = [];
  final List<String> attachments = [];
  final Map<int, List<ChatMessage>> chatMessages = {};
  final Map<int, List<ToolRun>> chatToolDocks = {};
  final Map<int, List<String>> chatAttachments = {};
  final List<String> chatTitles = ['New Chat'];
  int currentChat = 0;

  String get chatTitle =>
      chatTitles.isEmpty ? 'New Chat' : chatTitles[currentChat];

  /// Aplatit tous les messages de toutes les conversations (pour l'historique).
  List<ChatMessage> allMessagesFlat() {
    final result = <ChatMessage>[];
    for (var i = 0; i < chatTitles.length; i++) {
      final msgs = i == currentChat ? messages : (chatMessages[i] ?? []);
      result.addAll(msgs);
    }
    return result;
  }

  /// Titres de conversation indexés par index de chat.
  Map<int, String> get chatTitleMap {
    final map = <int, String>{};
    for (var i = 0; i < chatTitles.length; i++) {
      map[i] = chatTitles[i];
    }
    return map;
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('chats');
    if (raw == null) return;
    try {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final chats = (data['chats'] as List).cast<Map<String, dynamic>>();
      chatTitles
        ..clear()
        ..addAll(chats.map((c) => c['title'] as String));
      chatMessages.clear();
      chatToolDocks.clear();
      for (var i = 0; i < chats.length; i++) {
        final msgs = (chats[i]['messages'] as List)
            .cast<Map<String, dynamic>>();
        chatMessages[i] = msgs
            .map((m) => ChatMessage.fromJson(m))
            .toList();
        final atts = chats[i]['attachments'] as List?;
        if (atts != null) chatAttachments[i] = atts.cast<String>().toList();
        final docks = chats[i]['toolDocks'] as List?;
        if (docks != null) {
          chatToolDocks[i] = docks
              .cast<Map<String, dynamic>>()
              .map(ToolRun.fromJson)
              .toList();
        }
      }
      currentChat = (data['current'] as int?) ?? 0;
      if (currentChat >= chatTitles.length) currentChat = 0;
      messages
        ..clear()
        ..addAll(chatMessages[currentChat] ?? []);
      toolDock
        ..clear()
        ..addAll(chatToolDocks[currentChat] ?? []);
      attachments
        ..clear()
        ..addAll(chatAttachments[currentChat] ?? []);
      notifyListeners();
    } catch (e) {
      AppLogger.error('load chats failed: $e');
    }
  }

  /// Charge les conversations depuis SQLite (source de vérité desktop).
  ///
  /// Retourne `true` si des données ont été chargées, `false` sinon (l'appelant
  /// peut alors se rabattre sur SharedPreferences).
  Future<bool> loadFromDatabase() async {
    try {
      if (!await DatabaseService.instance.hasConversations()) return false;
      final convs = await DatabaseService.instance.getConversations();
      if (convs == null || convs.isEmpty) return false;
      chatTitles.clear();
      chatMessages.clear();
      chatToolDocks.clear();
      chatAttachments.clear();
      for (var i = 0; i < convs.length; i++) {
        final c = convs[i];
        final id = c['id']?.toString() ?? '';
        chatTitles.add(c['title']?.toString() ?? 'New Chat');
        final msgs = await DatabaseService.instance.getMessages(id);
        chatMessages[i] = msgs
            .map((m) => ChatMessage(
                  isUser: m['role'] == 'user',
                  text: m['content']?.toString() ?? '',
                ))
            .toList();
        final runs = await DatabaseService.instance.getToolRuns(id);
        chatToolDocks[i] = runs
            .map((r) => ToolRun(
                  name: r['tool_name']?.toString() ?? '',
                  input: r['input']?.toString() ?? '',
                  output: r['output']?.toString() ?? '',
                  ok: (r['ok'] as int?) != 0,
                ))
            .toList();
        final atts = await DatabaseService.instance.getAttachments(id);
        chatAttachments[i] =
            atts.map((a) => a['path']?.toString() ?? '').toList();
      }
      currentChat = 0;
      messages
        ..clear()
        ..addAll(chatMessages[0] ?? []);
      toolDock
        ..clear()
        ..addAll(chatToolDocks[0] ?? []);
      attachments
        ..clear()
        ..addAll(chatAttachments[0] ?? []);
      notifyListeners();
      return true;
    } catch (e) {
      AppLogger.error('loadFromDatabase failed: $e');
      return false;
    }
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    final chats = <Map<String, dynamic>>[];
    for (var i = 0; i < chatTitles.length; i++) {
      final msgs = i == currentChat ? messages : (chatMessages[i] ?? []);
      chats.add({
        'title': chatTitles[i],
        'messages': msgs.map((m) => m.toJson()).toList(),
        'toolDocks': (i == currentChat ? toolDock : (chatToolDocks[i] ?? []))
            .map((r) => r.toJson())
            .toList(),
        'attachments': (i == currentChat ? attachments : (chatAttachments[i] ?? []))
            .toList(),
      });
    }
    try {
      await prefs.setString(
        'chats',
        jsonEncode({'chats': chats, 'current': currentChat}),
      );
    } catch (e) {
      AppLogger.error('save chats failed: $e');
    }
  }

  /// Exporte toutes les conversations (y compris toolRuns et pièces jointes).
  Map<String, dynamic> exportAll() {
    final chats = <Map<String, dynamic>>[];
    for (var i = 0; i < chatTitles.length; i++) {
      final msgs = i == currentChat ? messages : (chatMessages[i] ?? []);
      chats.add({
        'title': chatTitles[i],
        'messages': msgs.map((m) => m.toJson()).toList(),
        'toolDocks': (i == currentChat ? toolDock : (chatToolDocks[i] ?? []))
            .map((r) => r.toJson())
            .toList(),
        'attachments': (i == currentChat ? attachments : (chatAttachments[i] ?? []))
            .toList(),
      });
    }
    return {'chats': chats, 'current': currentChat};
  }

  /// Restaure des conversations depuis un export (remplace l'état).
  Future<void> restoreAll(Map<String, dynamic> data) async {
    await load();
    chatTitles.clear();
    chatMessages.clear();
    chatToolDocks.clear();
    chatAttachments.clear();
    final chats = (data['chats'] as List? ?? []).cast<Map<String, dynamic>>();
    for (final c in chats) {
      final msgs = (c['messages'] as List? ?? []).cast<Map<String, dynamic>>();
      chatMessages[chatTitles.length] =
          msgs.map((m) => ChatMessage.fromJson(m)).toList();
      final docks = (c['toolDocks'] as List? ?? []).cast<Map<String, dynamic>>();
      chatToolDocks[chatTitles.length] =
          docks.map((d) => ToolRun.fromJson(d)).toList();
      final atts = c['attachments'] as List?;
      if (atts != null) {
        chatAttachments[chatTitles.length] = atts.cast<String>().toList();
      }
      chatTitles.add(c['title'] as String? ?? 'New Chat');
    }
    if (chats.isEmpty) chatTitles.add('New Chat');
    currentChat = (data['current'] as int?) ?? 0;
    if (currentChat >= chatTitles.length) currentChat = 0;
    messages
      ..clear()
      ..addAll(chatMessages[currentChat] ?? []);
    toolDock
      ..clear()
      ..addAll(chatToolDocks[currentChat] ?? []);
    attachments
      ..clear()
      ..addAll(chatAttachments[currentChat] ?? []);
    notifyListeners();
    await save();
  }
}