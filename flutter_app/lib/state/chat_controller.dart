import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../chat/chat_message.dart';
import '../logger.dart';

class ChatController extends ChangeNotifier {
  final List<ChatMessage> messages = [];
  final List<ToolRun> toolDock = [];
  final List<String> attachments = [];
  final Map<int, List<ChatMessage>> chatMessages = {};
  final Map<int, List<ToolRun>> chatToolDocks = {};
  final List<String> chatTitles = ['New Chat'];
  int currentChat = 0;

  String get chatTitle =>
      chatTitles.isEmpty ? 'New Chat' : chatTitles[currentChat];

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
            .map(
              (m) => ChatMessage(
                isUser: m['isUser'] as bool? ?? true,
                text: m['text'] as String? ?? '',
                tokensPerSec: (m['tps'] as num?)?.toDouble(),
              ),
            )
            .toList();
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
      notifyListeners();
    } catch (e) {
      AppLogger.error('load chats failed: $e');
    }
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    final chats = <Map<String, dynamic>>[];
    for (var i = 0; i < chatTitles.length; i++) {
      final msgs = i == currentChat ? messages : (chatMessages[i] ?? []);
      chats.add({
        'title': chatTitles[i],
        'messages': msgs
            .map(
              (m) => {
                'isUser': m.isUser,
                'text': m.text,
                'tps': (m.tokensPerSec?.isFinite ?? false)
                    ? m.tokensPerSec
                    : null,
              },
            )
            .toList(),
        'toolDocks': (i == currentChat ? toolDock : (chatToolDocks[i] ?? []))
            .map((r) => r.toJson())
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
}