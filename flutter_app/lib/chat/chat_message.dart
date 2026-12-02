import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../l10n/app_localizations.dart';
import '../Parametres/Parametres/settings_colors.dart';
import '../Parametres/Parametres/appearance.dart';

/// Une exécution d'outil (terminal, sandbox, etc.) à afficher dans la bulle.
class ToolRun {
  final String name;
  final String input;
  final String output;
  final bool ok;
  final String kind;
  final String sessionId;
  final bool pinned;
  final String url;

  ToolRun({
    required this.name,
    required this.input,
    required this.output,
    required this.ok,
    this.kind = 'other',
    this.sessionId = '',
    this.pinned = false,
    this.url = '',
  });

  ToolRun withUrl(String value) => ToolRun(
        name: name,
        input: input,
        output: output,
        ok: ok,
        kind: kind,
        sessionId: sessionId,
        pinned: pinned,
        url: value,
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'input': input,
        'output': output,
        'ok': ok,
        'kind': kind,
        'sessionId': sessionId,
        'pinned': pinned,
        'url': url,
      };

  factory ToolRun.fromJson(Map<String, dynamic> json) => ToolRun(
        name: json['name'] as String? ?? '',
        input: json['input'] as String? ?? '',
        output: json['output'] as String? ?? '',
        ok: json['ok'] as bool? ?? true,
        kind: json['kind'] as String? ?? 'other',
        sessionId: json['sessionId'] as String? ?? '',
        pinned: json['pinned'] as bool? ?? false,
        url: json['url'] as String? ?? '',
      );
}

/// Modèle d'un message de conversation.
class ChatMessage {
  final bool isUser;
  final String text;
  final double? tokensPerSec;
  final List<ToolRun> toolRuns;

  ChatMessage({
    required this.isUser,
    required this.text,
    this.tokensPerSec,
    List<ToolRun>? toolRuns,
  }) : toolRuns = toolRuns ?? const [];

  Map<String, dynamic> toJson() => {
        'isUser': isUser,
        'text': text,
        'tps': (tokensPerSec?.isFinite ?? false) ? tokensPerSec : null,
        'toolRuns': toolRuns.map((r) => r.toJson()).toList(),
      };

  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
        isUser: json['isUser'] as bool? ?? true,
        text: json['text'] as String? ?? '',
        tokensPerSec: (json['tps'] as num?)?.toDouble(),
        toolRuns: (json['toolRuns'] as List?)
                ?.map((r) => ToolRun.fromJson(r as Map<String, dynamic>))
                .toList() ??
            const [],
      );
}

/// Bulle affichant un message (utilisateur ou modèle) avec actions.
class ChatMessageBubble extends StatelessWidget {
  final ChatMessage message;
  final String? modelName;
  final SettingsColors colors;
  final VoidCallback onRegenerate;
  final void Function(ToolRun run)? onDetachTool;
  final void Function(String code, String runtime)? onPreviewCode;

  const ChatMessageBubble({
    super.key,
    required this.message,
    required this.colors,
    required this.onRegenerate,
    this.modelName,
    this.onDetachTool,
    this.onPreviewCode,
  });

  @override
  Widget build(BuildContext context) {
    final isUser = message.isUser;
    final appearance =
        AppearanceScope.of(context) ?? const AppearanceSettings();
    final l = AppLocalizations.of(context)!;
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 600),
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isUser
              ? colors.accent.withOpacity(0.85)
              : colors.panel2,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: colors.border),
          boxShadow: [
            BoxShadow(
              color: (isUser ? colors.accent : Colors.black)
                  .withOpacity(0.15),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isUser ? l.you : (modelName ?? l.model),
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: isUser ? Colors.white70 : colors.muted,
              ),
            ),
            const SizedBox(height: 4),
            _MessageBody(
              text: message.text,
              textStyle: TextStyle(
                color: isUser ? Colors.white : colors.text,
                fontFamily: isUser ? appearance.chatUserFont : appearance.chatModelFont,
              ),
              colors: colors,
              onPreviewCode: onPreviewCode,
            ),
            if (isUser) ...[
              const SizedBox(height: 6),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: Icon(Icons.copy, size: 14, color: Colors.white70),
                    onPressed: () =>
                        Clipboard.setData(ClipboardData(text: message.text)),
                    tooltip: l.copy,
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 24,
                      minHeight: 24,
                    ),
                  ),
                ],
              ),
            ],
            if (!isUser && message.toolRuns.isNotEmpty) ...[
              const SizedBox(height: 8),
              ...message.toolRuns.map(
                (r) => _ToolRunCard(
                  run: r,
                  colors: colors,
                  onDetach: onDetachTool == null ? null : () => onDetachTool!(r),
                ),
              ),
            ],
            if (!isUser) ...[
              const SizedBox(height: 6),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (message.tokensPerSec != null)
                    Text(
                      '${message.tokensPerSec!.toStringAsFixed(1)} tok/s',
                      style: TextStyle(fontSize: 13, color: colors.muted),
                    ),
                  const SizedBox(width: 20),
                  IconButton(
                    icon: Icon(Icons.refresh, size: 14, color: colors.muted),
                    onPressed: onRegenerate,
                    tooltip: l.regenerate,
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 24,
                      minHeight: 24,
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.copy, size: 14, color: colors.muted),
                    onPressed: () =>
                        Clipboard.setData(ClipboardData(text: message.text)),
                    tooltip: l.copy,
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 24,
                      minHeight: 24,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Rend le texte du message et isole chaque bloc de code dans une fenêtre.
class _MessageBody extends StatelessWidget {
  final String text;
  final TextStyle textStyle;
  final SettingsColors colors;
  final void Function(String code, String runtime)? onPreviewCode;

  const _MessageBody({
    required this.text,
    required this.textStyle,
    required this.colors,
    this.onPreviewCode,
  });

  static String _runtimeFor(String lang, String code) {
    final l = lang.toLowerCase();
    if (l == 'jsx' || l == 'tsx' || l == 'react') return 'react';
    if (l == 'html') return 'html';
    if (l == 'css') return 'css';
    if (l == 'js' || l == 'javascript') return 'js';
    if (code.contains('createRoot') ||
        code.contains('ReactDOM') ||
        RegExp(r'<[A-Z]').hasMatch(code)) {
      return 'react';
    }
    return 'html';
  }

  @override
  Widget build(BuildContext context) {
    final re = RegExp(r'```([a-zA-Z0-9_+\-]*)[ \t]*\r?\n([\s\S]*?)```');
    final matches = re.allMatches(text).toList();
    if (matches.isEmpty) {
      return Text(text, style: textStyle);
    }
    final children = <Widget>[];
    var last = 0;
    for (final m in matches) {
      final before = text.substring(last, m.start).trim();
      if (before.isNotEmpty) {
        children.add(Text(before, style: textStyle));
      }
      final lang = m.group(1) ?? '';
      final code = (m.group(2) ?? '').trimRight();
      if (code.isNotEmpty) {
        final runtime = _runtimeFor(lang, code);
        children.add(
          _CodeWindow(
            code: code,
            language: lang.isEmpty ? runtime : lang,
            colors: colors,
            onPreview: onPreviewCode == null
                ? null
                : () => onPreviewCode!(code, runtime),
          ),
        );
      }
      last = m.end;
    }
    final after = text.substring(last).trim();
    if (after.isNotEmpty) {
      children.add(Text(after, style: textStyle));
    }
    if (children.isEmpty) return Text(text, style: textStyle);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
  }
}

/// Fenêtre de code isolée dans la bulle, avec uniquement un bouton Voir.
class _CodeWindow extends StatelessWidget {
  final String code;
  final String language;
  final SettingsColors colors;
  final VoidCallback? onPreview;

  const _CodeWindow({
    required this.code,
    required this.language,
    required this.colors,
    this.onPreview,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.35),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.06),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(10),
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.code, size: 14, color: colors.muted),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    language,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: colors.muted,
                    ),
                  ),
                ),
                if (onPreview != null)
                  TextButton.icon(
                    onPressed: onPreview,
                    icon: Icon(Icons.visibility, size: 14, color: colors.accent),
                    label: Text(
                      'Voir',
                      style: TextStyle(fontSize: 13, color: colors.accent),
                    ),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(0, 26),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
              ],
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 260),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.all(10),
              child: SelectableText(
                code,
                style: TextStyle(
                  fontSize: 15,
                  color: colors.text,
                  fontFamily: 'Consolas',
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Carte affichant une exécution d'outil (commande/code + sortie).
class _ToolRunCard extends StatelessWidget {
  final ToolRun run;
  final SettingsColors colors;
  final VoidCallback? onDetach;

  const _ToolRunCard({required this.run, required this.colors, this.onDetach});

  @override
  Widget build(BuildContext context) {
    final accent = run.ok ? const Color(0xFF3FB950) : const Color(0xFFF85149);
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.25),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accent.withOpacity(0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: accent.withOpacity(0.15),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(10),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  run.ok ? Icons.check_circle : Icons.error,
                  size: 14,
                  color: accent,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    run.name,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: accent,
                    ),
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.copy, size: 13, color: colors.muted),
                  onPressed: () => Clipboard.setData(
                    ClipboardData(text: '${run.input}\n\n${run.output}'),
                  ),
                  tooltip: AppLocalizations.of(context)!.copy,
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 22,
                    minHeight: 22,
                  ),
                ),
                if (onDetach != null)
                  IconButton(
                    icon: Icon(
                      Icons.open_in_new,
                      size: 13,
                      color: colors.muted,
                    ),
                    onPressed: onDetach,
                    tooltip: 'Détacher',
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 22,
                      minHeight: 22,
                    ),
                  ),
              ],
            ),
          ),
          if (run.input.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 2),
              child: SelectableText(
                run.input,
                style: TextStyle(
                  fontSize: 15,
                  color: colors.text,
                  fontFamily: 'Consolas',
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 220),
              child: SingleChildScrollView(
                child: SelectableText(
                  run.output.isEmpty ? '(aucune sortie)' : run.output,
                  style: TextStyle(
                    fontSize: 15,
                    color: run.ok ? colors.text : accent,
                    fontFamily: 'Consolas',
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}