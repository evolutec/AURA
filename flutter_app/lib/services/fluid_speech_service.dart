import 'dart:async';
import 'dart:convert';
import 'dart:ffi' show Abi;
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

class FluidSpeechService {
  static const _modelName = 'fluid-speech-pro-q8_0.gguf';
  static const _modelUrl =
      'https://huggingface.co/FluidVoice-Labs/fluid-speech-pro-gguf/resolve/main/$_modelName';
  static const _modelSize = 940663968;
  static const _modelSha =
      '1b9c613fe3b058895885105e696c203a1a0b47c37eace80d18b51e20dcdc5ffd';

  static const _windowsRuntime =
      'https://github.com/mudler/parakeet.cpp/releases/download/v0.6.1/parakeet-v0.6.1-bin-win-cpu-x64.zip';
  static const _windowsRuntimeSha =
      'd74b4e857f75f91ae215c5e91ec42bf15ec84ed3a369423c134dbd6422243ed8';
  static const _linuxRuntime =
      'https://github.com/mudler/parakeet.cpp/releases/download/v0.6.1/parakeet-v0.6.1-bin-linux-cpu-x64.tar.gz';
  static const _linuxRuntimeSha =
      'cce60d122ab72e1068cd0d164e54a21655a0b83f1b9c21befc20124f5a972c10';
  static const _macRuntime =
      'https://github.com/mudler/parakeet.cpp/releases/download/v0.6.1/parakeet-v0.6.1-bin-macos-metal-arm64.tar.gz';
  static const _macRuntimeSha =
      'bc97b5e6253e928d1127f48f08242324317495ef8708e31db1e09b9537d1bb74';

  Process? _server;
  int? _port;
  String? _serverPath;
  String? _modelPath;
  String _stderr = '';
  bool _serverExited = false;
  Future<void>? _preparing;

  /// Chemin personnalisé pour le modèle (défini via DownloadManager)
  String? _customModelPath;

  bool get isReady => _server != null && _port != null;

  /// Définit le chemin personnalisé pour le modèle Fluid Speech Pro
  void setCustomModelPath(String? path) {
    _customModelPath = path;
  }

  Future<void> prepare({required ValueChanged<double> onProgress}) async {
    final active = _preparing;
    if (active != null) {
      await active;
      onProgress(1);
      return;
    }

    final operation = _prepare(onProgress);
    _preparing = operation;
    try {
      await operation;
    } finally {
      if (identical(_preparing, operation)) _preparing = null;
    }
  }

  Future<void> _prepare(ValueChanged<double> onProgress) async {
    final directory = await _supportDirectory();
    final runtime = _runtimeInfo();
    final runtimeFile = File(
      '${directory.path}${Platform.pathSeparator}${runtime.archiveName}',
    );

    // Utiliser le modèle personnalisé s'il est fourni, sinon le télécharger
    File modelFile;
    if (_customModelPath != null) {
      modelFile = File(_customModelPath!);
      if (!modelFile.existsSync()) {
        throw StateError('Custom Fluid Speech Pro model not found: $_customModelPath');
      }
      onProgress(0.4);
    } else {
      modelFile = File(
        '${directory.path}${Platform.pathSeparator}$_modelName',
      );
      onProgress(0);
      await _downloadVerified(
        _modelUrl,
        modelFile,
        _modelSize,
        _modelSha,
        (progress) => onProgress(progress * 0.6),
      );
    }
    // Le runtime (parakeet-server) est toujours requis, quel que soit le modèle
    await _ensureRuntime(
      runtimeFile,
      directory,
      runtime,
      (progress) => onProgress(0.6 + progress * 0.25),
    );
    _modelPath = modelFile.path;
    await _startServer();
    onProgress(1);
  }

  Future<Directory> _supportDirectory() async {
    final support = await getApplicationSupportDirectory();
    final directory = Directory(
      '${support.path}${Platform.pathSeparator}aura_voice${Platform.pathSeparator}fluid_speech',
    );
    await directory.create(recursive: true);
    return directory;
  }

  Future<void> _ensureRuntime(
    File archiveFile,
    Directory directory,
    ({String url, int size, String sha, String archiveName}) runtime,
    ValueChanged<double> onProgress,
  ) async {
    if (_serverPath != null && File(_serverPath!).existsSync()) return;
    await _downloadVerified(
      runtime.url,
      archiveFile,
      runtime.size,
      runtime.sha,
      (progress) => onProgress(progress * 0.4),
    );

    final runtimeDirectory = Directory(
      '${directory.path}${Platform.pathSeparator}runtime-v0.6.1',
    );
    final executableName = Platform.isWindows
        ? 'parakeet-server.exe'
        : 'parakeet-server';
    var executable = _findRuntimeExecutable(runtimeDirectory, executableName);
    if (executable == null) {
      runtimeDirectory.createSync(recursive: true);
      final bytes = await archiveFile.readAsBytes();
      final entries = runtime.archiveName.endsWith('.zip')
          ? ZipDecoder().decodeBytes(bytes)
          : TarDecoder().decodeBytes(GZipDecoder().decodeBytes(bytes));
      for (final entry in entries.files) {
        if (!entry.isFile) continue;
        final parts = entry.name.replaceAll('\\', '/').split('/');
        if (parts.any((part) => part == '..') ||
            entry.name.startsWith('/') ||
            RegExp(r'^[A-Za-z]:').hasMatch(entry.name)) {
          throw const FormatException(
            'Unsafe path in Fluid Speech runtime archive.',
          );
        }
        final output = File(
          '${runtimeDirectory.path}${Platform.pathSeparator}${parts.join(Platform.pathSeparator)}',
        );
        await output.parent.create(recursive: true);
        await output.writeAsBytes(entry.content, flush: true);
      }
    }

    executable ??= _findRuntimeExecutable(runtimeDirectory, executableName);
    if (executable == null) {
      throw FileSystemException(
        'parakeet-server was not found in the downloaded runtime.',
      );
    }
    if (!Platform.isWindows) {
      final result = await Process.run('chmod', ['+x', executable.path]);
      if (result.exitCode != 0) {
        throw ProcessException(
          'chmod',
          ['+x', executable.path],
          result.stderr.toString(),
          result.exitCode,
        );
      }
    }
    _serverPath = executable.path;
    onProgress(1);
  }

  File? _findRuntimeExecutable(Directory directory, String executableName) {
    if (!directory.existsSync()) return null;
    return directory
        .listSync(recursive: true)
        .whereType<File>()
        .where(
          (file) =>
              file.path.split(Platform.pathSeparator).last == executableName,
        )
        .firstOrNull;
  }

  ({String url, int size, String sha, String archiveName}) _runtimeInfo() {
    if (Platform.isWindows && Abi.current() == Abi.windowsX64) {
      return (
        url: _windowsRuntime,
        size: 1789301,
        sha: _windowsRuntimeSha,
        archiveName: 'parakeet-runtime-win.zip',
      );
    }
    if (Platform.isLinux && Abi.current() == Abi.linuxX64) {
      return (
        url: _linuxRuntime,
        size: 2727511,
        sha: _linuxRuntimeSha,
        archiveName: 'parakeet-runtime-linux.tar.gz',
      );
    }
    if (Platform.isLinux && Abi.current() == Abi.linuxArm64) {
      return (
        url: 'https://github.com/mudler/parakeet.cpp/releases/download/v0.6.1/parakeet-v0.6.1-bin-linux-cpu-arm64.tar.gz',
        size: 2448702,
        sha: '85b6dafce8a984d0971d94865da5e2e50e111604fb6e7030f5b599dc2616c8db',
        archiveName: 'parakeet-runtime-linux-arm64.tar.gz',
      );
    }
    if (Platform.isMacOS && Abi.current() == Abi.macosArm64) {
      return (
        url: _macRuntime,
        size: 2587801,
        sha: _macRuntimeSha,
        archiveName: 'parakeet-runtime-macos.tar.gz',
      );
    }
    if (Platform.isMacOS && Abi.current() == Abi.macosX64) {
      return (
        url: 'https://github.com/mudler/parakeet.cpp/releases/download/v0.6.1/parakeet-v0.6.1-bin-macos-cpu-x64.tar.gz',
        size: 2753061,
        sha: '82392069ea091c896dcf86fb5d86f20d107c71f6bad4b9e79a114523d98fb643',
        archiveName: 'parakeet-runtime-macos-x64.tar.gz',
      );
    }
    throw UnsupportedError(
      'Fluid Speech Pro runtime is unavailable on this platform.',
    );
  }

  Future<void> _downloadVerified(
    String url,
    File target,
    int expectedSize,
    String expectedSha,
    ValueChanged<double> onProgress,
  ) async {
    if (await _isValidFile(target, expectedSize, expectedSha)) {
      onProgress(1);
      return;
    }
    final partial = File('${target.path}.part');
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 30);
    RandomAccessFile? output;
    var digestResult = '';
    try {
      final request = await client.getUrl(Uri.parse(url));
      request.headers.set(HttpHeaders.userAgentHeader, 'AURA/1.0');
      final response = await request.close();
      if (response.statusCode != HttpStatus.ok) {
        await response.drain<void>();
        throw HttpException(
          'Download failed with HTTP ${response.statusCode}.',
        );
      }
      if (response.contentLength >= 0 &&
          response.contentLength != expectedSize) {
        throw HttpException('Unexpected file size from $url.');
      }

      var received = 0;
      final digestOutput = ChunkedConversionSink<Digest>.withCallback(
        (values) => digestResult = values.single.toString(),
      );
      final digestInput = sha256.startChunkedConversion(digestOutput);
      output = await partial.open(mode: FileMode.write);
      await for (final chunk in response) {
        received += chunk.length;
        if (received > expectedSize) {
          throw HttpException('Downloaded file is larger than expected.');
        }
        digestInput.add(chunk);
        await output.writeFrom(chunk);
        onProgress(received / expectedSize);
      }
      digestInput.close();
      await output.flush();
      await output.close();
      output = null;
      if (received != expectedSize || digestResult != expectedSha) {
        throw HttpException(
          'Downloaded file failed size or SHA-256 validation.',
        );
      }
      if (await target.exists()) await target.delete();
      await partial.rename(target.path);
      await File('${target.path}.sha256')
          .writeAsString(expectedSha, flush: true);
    } catch (_) {
      if (await partial.exists()) await partial.delete();
      rethrow;
    } finally {
      if (output != null) await output.close();
      client.close(force: true);
    }
  }

  Future<bool> _isValidFile(File file, int size, String expectedSha) async {
    if (!await file.exists() || await file.length() != size) return false;
    final marker = File('${file.path}.sha256');
    if (await marker.exists() &&
        (await marker.readAsString()).trim() == expectedSha) {
      return true;
    }
    final digest = await sha256.bind(file.openRead()).first;
    if (digest.toString() != expectedSha) return false;
    await marker.writeAsString(expectedSha, flush: true);
    return true;
  }

  Future<void> _startServer() async {
    if (_server != null && _port != null && !_serverExited) return;
    if (_server != null) await stop();
    final modelPath = _modelPath;
    final serverPath = _serverPath;
    if (modelPath == null || serverPath == null) {
      throw StateError('Fluid Speech Pro runtime is not prepared.');
    }
    final socket = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final port = socket.port;
    await socket.close();
    _stderr = '';
    _serverExited = false;
    _server = await Process.start(
      serverPath,
      ['--model', modelPath, '--port', '$port', '--threads', '4'],
      workingDirectory: File(serverPath).parent.path,
      mode: ProcessStartMode.normal,
    );
    _server!.stdout.transform(utf8.decoder).listen((_) {});
    _server!.stderr.transform(utf8.decoder).listen((data) => _stderr += data);
    _server!.exitCode.then((_) => _serverExited = true);
    _port = port;

    final deadline = DateTime.now().add(const Duration(minutes: 2));
    try {
      while (DateTime.now().isBefore(deadline)) {
        if (_serverExited) {
          throw ProcessException(serverPath, const [], _stderr);
        }
        try {
          final connection = await Socket.connect(
            InternetAddress.loopbackIPv4,
            port,
            timeout: const Duration(milliseconds: 250),
          );
          await connection.close();
          return;
        } on SocketException {
          await Future<void>.delayed(const Duration(milliseconds: 250));
        }
      }
      throw TimeoutException('Fluid Speech Pro server did not start: $_stderr');
    } catch (_) {
      await stop();
      rethrow;
    }
  }

  Future<String> transcribe(Float32List samples) async {
    final port = _port;
    if (port == null) throw StateError('Fluid Speech Pro is not running.');
    final client = HttpClient();
    final boundary = 'aura-${DateTime.now().microsecondsSinceEpoch}';
    try {
      final request = await client.postUrl(
        Uri.parse('http://127.0.0.1:$port/v1/audio/transcriptions'),
      );
      request.headers.contentType = ContentType(
        'multipart',
        'form-data',
        parameters: {'boundary': boundary},
      );
      request.add(
        utf8.encode(
          '--$boundary\r\n'
          'Content-Disposition: form-data; name="file"; filename="speech.wav"\r\n'
          'Content-Type: audio/wav\r\n\r\n',
        ),
      );
      request.add(_wavBytes(samples));
      request.add(
        utf8.encode(
          '\r\n--$boundary\r\n'
          'Content-Disposition: form-data; name="response_format"\r\n\r\n'
          'json\r\n--$boundary--\r\n',
        ),
      );
      final response = await request.close().timeout(
        const Duration(seconds: 90),
      );
      final body = await response.transform(utf8.decoder).join();
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException(
          'Fluid Speech Pro returned HTTP ${response.statusCode}: $body',
        );
      }
      final decoded = jsonDecode(body) as Map<String, dynamic>;
      return decoded['text']?.toString().trim() ?? '';
    } finally {
      client.close(force: true);
    }
  }

  Uint8List _wavBytes(Float32List samples) {
    final bytes = Uint8List(44 + samples.length * 2);
    final data = ByteData.sublistView(bytes);
    void writeAscii(int offset, String value) {
      for (var index = 0; index < value.length; index++) {
        bytes[offset + index] = value.codeUnitAt(index);
      }
    }

    writeAscii(0, 'RIFF');
    data.setUint32(4, bytes.length - 8, Endian.little);
    writeAscii(8, 'WAVE');
    writeAscii(12, 'fmt ');
    data.setUint32(16, 16, Endian.little);
    data.setUint16(20, 1, Endian.little);
    data.setUint16(22, 1, Endian.little);
    data.setUint32(24, 16000, Endian.little);
    data.setUint32(28, 32000, Endian.little);
    data.setUint16(32, 2, Endian.little);
    data.setUint16(34, 16, Endian.little);
    writeAscii(36, 'data');
    data.setUint32(40, samples.length * 2, Endian.little);
    for (var index = 0; index < samples.length; index++) {
      final value = (samples[index].clamp(-1.0, 1.0) * 32767).round();
      data.setInt16(44 + index * 2, value, Endian.little);
    }
    return bytes;
  }

  Future<void> stop() async {
    final process = _server;
    _server = null;
    _port = null;
    _serverExited = false;
    if (process != null) {
      process.kill();
      await process.exitCode;
    }
  }

  Future<void> dispose() => stop();
}
