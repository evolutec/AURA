import 'package:flutter/material.dart';
import 'package:webview_flutter_windows/webview_flutter_windows.dart';

import '../logger.dart';
import 'browser_registry.dart';

class BrowserView extends StatefulWidget {
  final String url;
  final double? height;
  final String? sessionId;
  final ValueChanged<String>? onUrlChanged;

  const BrowserView({
    super.key,
    required this.url,
    this.height,
    this.sessionId,
    this.onUrlChanged,
  });

  @override
  State<BrowserView> createState() => _BrowserViewState();
}

class _BrowserViewState extends State<BrowserView>
    with AutomaticKeepAliveClientMixin {
  WebviewController? _controller;
  String? _error;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final c = WebviewController();
    final initialUrl = widget.url;
    if (widget.sessionId != null) BrowserRegistry.begin(widget.sessionId!);
    try {
      await BrowserRegistry.initializeEnvironment();
      await c.initialize();
      if (!mounted) {
        c.dispose();
        return;
      }
      setState(() => _controller = c);
      c.url.listen((u) {
        if (u.isNotEmpty && widget.sessionId != null) {
          BrowserRegistry.setUrl(widget.sessionId!, u);
          widget.onUrlChanged?.call(u);
        }
      });
      await c.loadUrl(initialUrl);
      if (!mounted) {
        await c.dispose();
        return;
      }
      if (widget.sessionId != null) {
        BrowserRegistry.register(widget.sessionId!, c);
      }
      AppLogger.info(
        'BrowserView init url=${widget.url} sid=${widget.sessionId}',
      );
    } catch (e) {
      if (mounted) {
        if (widget.sessionId != null) BrowserRegistry.fail(widget.sessionId!, e);
        setState(() {
          _controller = null;
          _error = e.toString();
        });
      }
      AppLogger.error('BrowserView init failed: $e');
      c.dispose();
    }
  }

  @override
  void didUpdateWidget(BrowserView old) {
    super.didUpdateWidget(old);
    final c = _controller;
    if (c == null) return;
    if (old.url != widget.url &&
        BrowserRegistry.getUrl(widget.sessionId ?? '') != widget.url) {
      c.loadUrl(widget.url);
    }
    if (old.sessionId != widget.sessionId) {
      if (old.sessionId != null) {
        BrowserRegistry.unregister(old.sessionId!, c);
      }
      if (widget.sessionId != null) {
        BrowserRegistry.register(widget.sessionId!, c);
      }
    }
  }

  @override
  void dispose() {
    final controller = _controller;
    if (widget.sessionId != null && controller != null) {
      BrowserRegistry.unregister(widget.sessionId!, controller);
    }
    controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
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
