import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../chat/chat_message.dart';
import 'Parametres/settings_colors.dart';

class ToolHistoryPage extends StatelessWidget {
  final List<ChatMessage> allMessages;
  final Map<int, String> chatTitles;
  final SettingsColors colors;

  const ToolHistoryPage({
    super.key,
    required this.allMessages,
    required this.chatTitles,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    final entries = <_ToolHistoryEntry>[];
    allMessages.asMap().forEach((chatIndex, message) {
      for (final run in message.toolRuns) {
        entries.add(_ToolHistoryEntry(
          run: run,
          chatTitle: chatTitles[chatIndex] ?? 'Chat $chatIndex',
        ));
      }
    });
    entries.sort((a, b) => b.run.name.compareTo(a.run.name));

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Historique des outils',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: colors.text,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '${entries.length} appel(s) au total',
          style: TextStyle(fontSize: 14, color: colors.muted),
        ),
        const SizedBox(height: 16),
        if (entries.isEmpty)
          Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Text(
                'Aucun appel d\'outil enregistré.',
                style: TextStyle(color: colors.muted, fontSize: 15),
              ),
            ),
          )
        else
          ...entries.map((e) => _ToolHistoryCard(entry: e, colors: colors)),
      ],
    );
  }
}

class _ToolHistoryEntry {
  final ToolRun run;
  final String chatTitle;
  _ToolHistoryEntry({required this.run, required this.chatTitle});
}

class _ToolHistoryCard extends StatelessWidget {
  final _ToolHistoryEntry entry;
  final SettingsColors colors;

  const _ToolHistoryCard({required this.entry, required this.colors});

  @override
  Widget build(BuildContext context) {
    final run = entry.run;
    final accent = run.ok ? const Color(0xFF3FB950) : const Color(0xFFF85149);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.25),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accent.withOpacity(0.5)),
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
                  size: 15,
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
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.copy, size: 13, color: colors.muted),
                  onPressed: () => Clipboard.setData(
                    ClipboardData(text: '${run.input}\n\n${run.output}'),
                  ),
                  tooltip: 'Copier',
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
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 6, 10, 2),
            child: Row(
              children: [
                Icon(Icons.chat_bubble_outline, size: 12, color: colors.muted),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    entry.chatTitle,
                    style: TextStyle(
                      fontSize: 12,
                      color: colors.muted,
                      fontStyle: FontStyle.italic,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          if (run.input.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 4, 10, 2),
              child: SelectableText(
                run.input,
                style: TextStyle(
                  fontSize: 13,
                  color: colors.text,
                  fontFamily: 'Consolas',
                ),
                maxLines: 4,
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 2, 10, 8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 120),
              child: SingleChildScrollView(
                child: SelectableText(
                  run.output.isEmpty ? '(aucune sortie)' : run.output,
                  style: TextStyle(
                    fontSize: 13,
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