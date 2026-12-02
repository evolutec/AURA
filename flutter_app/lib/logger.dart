import 'dart:async';
import 'dart:io';

class AppLogger {
  static File? _file;
  static IOSink? _sink;
  static const int _consoleMax = 500;
  static const int _maxLine = 2000;
  static const int _maxFileBytes = 2 * 1024 * 1024;
  static final List<String> _buffer = [];
  static bool _flushScheduled = false;

  static Future<void> init() async {
    try {
      final dir = Directory.current;
      _file = File('${dir.path}${Platform.pathSeparator}aura.log');
      _rotateIfNeeded();
      _sink = _file!.openWrite(mode: FileMode.append);
    } catch (_) {}
  }

  static void _rotateIfNeeded() {
    try {
      final f = _file;
      if (f == null || !f.existsSync()) return;
      if (f.lengthSync() < _maxFileBytes) return;
      final prev = File('${f.path}.prev');
      if (prev.existsSync()) prev.deleteSync();
      f.renameSync(prev.path);
    } catch (_) {}
  }

  static void log(String level, String message) {
    final m = message.trim();
    if (m.isEmpty ||
        m.toLowerCase() == 'null' ||
        RegExp(r'^null( null)*$').hasMatch(m.toLowerCase())) {
      return;
    }
    final raw = '[${DateTime.now().toIso8601String()}] [$level] $message';
    final line = raw.length > _maxLine ? '${raw.substring(0, _maxLine)}…' : raw;
    final console = line.length > _consoleMax
        ? '${line.substring(0, _consoleMax)}…'
        : line;
    // ignore: avoid_print
    print(console);
    _buffer.add(line);
    _scheduleFlush();
  }

  static void _scheduleFlush() {
    if (_flushScheduled) return;
    _flushScheduled = true;
    scheduleMicrotask(flush);
  }

  static void flush() {
    _flushScheduled = false;
    if (_buffer.isEmpty) return;
    final lines = List<String>.from(_buffer);
    _buffer.clear();
    try {
      _sink?.writeAll(lines.map((l) => '$l\n'));
      _sink?.flush();
    } catch (_) {
      try {
        _file?.writeAsStringSync('${lines.join('\n')}\n', mode: FileMode.append);
      } catch (_) {}
    }
  }

  static void info(String m) => log('INFO', m);
  static void warn(String m) => log('WARN', m);
  static void error(String m) => log('ERROR', m);
  static String get filePath => _file?.path ?? '';

  static Future<String> readAll() async {
    try {
      flush();
      if (_file == null) return '';
      if (!await _file!.exists()) return '';
      return await _file!.readAsString();
    } catch (e) {
      return 'Erreur lecture logs: $e';
    }
  }

  static void request(String tool, String payload) =>
      log('REQUEST', '$tool ${_oneLine(_mask(payload))}');
  static void response(String tool, String payload) =>
      log('RESPONSE', '$tool ${_oneLine(_mask(payload))}');

  /// Masque les valeurs potentiellement sensibles avant journalisation.
  static String _mask(String s) {
    var out = s;
    out = out.replaceAllMapped(RegExp(r'(sk-[A-Za-z0-9_\-]{8,})'), (_) => 'sk-***');
    out = out.replaceAllMapped(RegExp(r'(AKIA[0-9A-Z]{16})'), (_) => 'AKIA-***');
    out = out.replaceAllMapped(RegExp(r'(Bearer\s+)[A-Za-z0-9._\-]{8,}'), (m) => '${m.group(1)}***');
    out = out.replaceAllMapped(RegExp(
        r'("(api[_-]?key|token|password|secret|authorization|key)"?\s*:\s*"?)([^"\s}]+)'),
        (m) => '${m.group(1)}***');
    return out;
  }

  static String _oneLine(String s) {
    final one = s.replaceAll('\n', ' ').trim();
    return one.length > _maxLine ? '${one.substring(0, _maxLine)}…' : one;
  }
}