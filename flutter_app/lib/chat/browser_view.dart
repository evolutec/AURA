import 'package:flutter/material.dart';
import 'package:webview_flutter_windows/webview_flutter_windows.dart';

import '../logger.dart';
import 'browser_registry.dart';

class BrowserView extends StatefulWidget {
  final String url;
  final double? height;
  final String? sessionId;

  const BrowserView({super.key, required this.url, this.height, this.sessionId});

  @override
  State<BrowserView> createState() => _BrowserViewState();
}

class _BrowserViewState extends State<BrowserView> {
  WebviewController? _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final c = WebviewController();
    try {
      await c.initialize();
      if (!mounted) {
        c.dispose();
        return;
      }
      setState(() => _controller = c);
      c.url.listen((u) {
        if (u.isNotEmpty && widget.sessionId != null) {
          BrowserRegistry.setUrl(widget.sessionId!, u);
        }
      });
      if (widget.sessionId != null) {
        BrowserRegistry.register(widget.sessionId!, c);
      }
      await c.loadUrl(widget.url);
      AppLogger.info('BrowserView init url=${widget.url} sid=${widget.sessionId}');
    } catch (e) {
      _error = e.toString();
      AppLogger.error('BrowserView init failed: $e');
      c.dispose();
    }
  }

  @override
  void didUpdateWidget(BrowserView old) {
    super.didUpdateWidget(old);
    final c = _controller;
    if (c == null) return;
    if (old.url != widget.url) {
      c.loadUrl(widget.url);
    }
    if (old.sessionId != widget.sessionId) {
      if (old.sessionId != null) BrowserRegistry.unregister(old.sessionId!);
      if (widget.sessionId != null) {
        BrowserRegistry.register(widget.sessionId!, c);
      }
    }
  }

  @override
  void dispose() {
    if (widget.sessionId != null) BrowserRegistry.unregister(widget.sessionId!);
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    if (_error != null || c == null) {
      return Container(
        height: widget.height,
        color: Colors.black.withOpacity(0.25),
        alignment: Alignment.center,
        padding: const EdgeInsets.all(12),
        child: Text(
          _error != null
              ? 'Erreur: $_error'
              : 'Navigateur indisponible (WebView2 non initialisé)',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 11, color: Colors.redAccent),
        ),
      );
    }
    final child = Webview(c);
    if (widget.height != null) {
      return SizedBox(
        width: double.infinity,
        height: widget.height,
        child: child,
      );
    }
    return SizedBox(width: double.infinity, child: child);
  }
}