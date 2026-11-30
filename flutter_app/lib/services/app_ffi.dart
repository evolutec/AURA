import 'dart:convert';

import '../ffi/ffi_bindings.dart';
import '../logger.dart';

class AppFfiData {
  final String version;
  final List<dynamic> models;
  final Map<String, dynamic> hardware;

  const AppFfiData({
    required this.version,
    required this.models,
    required this.hardware,
  });

  static const empty = AppFfiData(
    version: 'Loading...',
    models: [],
    hardware: {},
  );
}

class AppFfi {
  static AppFfiData load() {
    try {
      final version = auraVersion();
      final models = json.decode(auraCatalogCompatibleJson()) as List<dynamic>;
      final hardware =
          json.decode(auraHardwareJson()) as Map<String, dynamic>;
      return AppFfiData(
        version: version,
        models: models,
        hardware: hardware,
      );
    } catch (e) {
      AppLogger.error('FFI load failed: $e');
      final msg = e.toString();
      final version = msg.contains('aura_core.dll')
          ? 'Cœur indisponible: aura_core.dll introuvable (voir AGENTS.md).'
          : 'Error: $e';
      return AppFfiData(
        version: version,
        models: const [],
        hardware: const {},
      );
    }
  }
}