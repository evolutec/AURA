import 'package:flutter/material.dart';

import '../../logger.dart';
import 'settings_colors.dart';

class LogsPage extends StatefulWidget {
  const LogsPage({super.key});

  @override
  State<LogsPage> createState() => _LogsPageState();
}

class _LogsPageState extends State<LogsPage> {
  String _content = 'Chargement...';
  final ScrollController _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final s = await AppLogger.readAll();
    final lines = s.split(RegExp(r'\r?\n'));
    final cleaned = <String>[];
    for (final l in lines) {
      final t = l.trim();
      if (t.isEmpty || t.toLowerCase() == 'null') continue;
      if (t.contains('maxTokenizationLineLength') ||
          t.contains('segmentation du texte')) continue;
      cleaned.add(l.trimRight());
    }
    final text = cleaned.isEmpty ? '(aucun log)' : cleaned.join('\n');
    if (mounted) {
      setState(() => _content = text);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          _scroll.jumpTo(0);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = SettingsColors.of(context)!;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                'Logs',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: colors.text,
                ),
              ),
              const Spacer(),
              IconButton(
                icon: Icon(Icons.refresh, color: colors.muted, size: 20),
                onPressed: _load,
                tooltip: 'Rafraîchir',
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: colors.panel2,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: colors.border),
              ),
              padding: const EdgeInsets.all(10),
              child: SingleChildScrollView(
                controller: _scroll,
                child: SelectableText(
                  _content,
                  style: TextStyle(
                    fontFamily: 'Consolas',
                    fontSize: 12,
                    height: 1.3,
                    color: colors.text,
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