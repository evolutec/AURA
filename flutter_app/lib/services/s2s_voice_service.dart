import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_soloud/flutter_soloud.dart';
import 'package:record/record.dart';

import '../llama_server.dart';
import '../logger.dart';

class S2SVoiceService {
  static const int _sampleRate = 16000;
  static const int _frameSamples = 320;
  static const int _preRollFrames = 10;
  static const int _silenceSamplesToCommit = _sampleRate * 7 ~/ 10;

  S2SVoiceService({required String? gpuVendor})
    : _server = LlamaServerProcess(idleMinutes: 0, gpuVendor: gpuVendor);

  final LlamaServerProcess _server;
  final AudioRecorder _recorder = AudioRecorder();
  final SoLoud _soloud = SoLoud.instance;
  final List<Uint8List> _preRoll = [];
  final BytesBuilder _pendingAudio = BytesBuilder(copy: false);

  StreamSubscription<Uint8List>? _audioSubscription;
  StreamSubscription<dynamic>? _socketSubscription;
  WebSocket? _socket;
  AudioSource? _outputSource;
  SoundHandle? _outputHandle;
  Completer<void>? _sessionReady;
  String? _loadedModel;
  String _repoQuant = '';
  String _instructions = '';
  String _voice = 'female';
  double _sensitivity = 0.5;
  double _quietSamples = 0;
  double _streamEnergy = 0;
  bool _enabled = false;
  bool _starting = false;
  int _startRequest = 0;
  bool _userSpeaking = false;
  bool _assistantSpeaking = false;
  bool _responsePending = false;
  bool _receivedAudio = false;
  bool _receivedText = false;
  VoidCallback? _onStateChanged;
  ValueChanged<String>? _onError;
  ValueChanged<String>? _onUserTurnStarted;
  ValueChanged<String>? _onUserTranscript;
  ValueChanged<String>? _onAssistantTextDelta;
  VoidCallback? _onAssistantTurnEnded;

  bool get isEnabled => _enabled || _starting;
  bool get isListening => _enabled;
  bool get isSpeaking => _assistantSpeaking;
  String? get loadedModel => _loadedModel;

  Future<void> prepareModel({
    required String repo,
    required String quantization,
    required ValueChanged<double> onProgress,
  }) async {
    final validatedRepo = _validateRepo(repo);
    final validatedQuant = _validateQuantization(quantization);
    final key = '$validatedRepo:$validatedQuant';
    if (_loadedModel == key && _server.isRunning) {
      onProgress(1);
      return;
    }
    if (_server.isRunning) await _server.kill();
    _loadedModel = null;
    _repoQuant = key;
    onProgress(0.05);
    await _server.startFromHuggingFace(key, reasoningOff: true);
    if (!_server.isRunning || _server.port == null) {
      throw StateError('The local speech model server did not become ready.');
    }
    _loadedModel = key;
    onProgress(1);
  }

  Future<void> releaseModel() async {
    if (_enabled || _starting) await stop();
    await _server.kill();
    _loadedModel = null;
  }

  String _validateRepo(String repo) {
    final value = repo.trim();
    if (!RegExp(r'^[A-Za-z0-9._-]+/[A-Za-z0-9._-]+$').hasMatch(value)) {
      throw const FormatException(
        'Use a public Hugging Face repository ID in owner/model form.',
      );
    }
    return value;
  }

  String _validateQuantization(String value) {
    final quantization = value.trim().toUpperCase();
    if (!const {'Q4_K_M', 'Q4_0', 'Q8_0', 'F16'}.contains(quantization)) {
      throw const FormatException('Unsupported GGUF quantization.');
    }
    return quantization;
  }

  Future<bool> start({
    required String repo,
    required String quantization,
    required String language,
    required double sensitivity,
    required String voice,
    required String instructions,
    required VoidCallback onStateChanged,
    required VoidCallback onUnavailable,
    required ValueChanged<String> onError,
    required ValueChanged<String> onUserTurnStarted,
    required ValueChanged<String> onUserTranscript,
    required ValueChanged<String> onAssistantTextDelta,
    required VoidCallback onAssistantTurnEnded,
    required ValueChanged<double> onModelProgress,
  }) async {
    if (_enabled) return true;
    if (_starting) return false;
    _starting = true;
    final request = ++_startRequest;
    _onStateChanged = onStateChanged;
    _onError = onError;
    _onUserTurnStarted = onUserTurnStarted;
    _onUserTranscript = onUserTranscript;
    _onAssistantTextDelta = onAssistantTextDelta;
    _onAssistantTurnEnded = onAssistantTurnEnded;
    _sensitivity = sensitivity.clamp(0.2, 0.9).toDouble();
    _voice = voice == 'male' ? 'male' : 'female';
    final spokenLanguage = switch (language.split('_').first.toLowerCase()) {
      'en' => 'English',
      'es' => 'Spanish',
      _ => 'French',
    };
    _instructions = [
      if (instructions.trim().isNotEmpty) instructions.trim(),
      'Respond in $spokenLanguage and keep spoken replies concise.',
    ].join('\n');

    try {
      if (!await _recorder.hasPermission()) {
        onUnavailable();
        return false;
      }
      await prepareModel(
        repo: repo,
        quantization: quantization,
        onProgress: onModelProgress,
      );
      if (request != _startRequest) return false;
      await _soloud.init();
      if (request != _startRequest) return false;
      final port = _server.port;
      if (port == null) {
        throw StateError(
          'The local speech model server has no listening port.',
        );
      }
      final url = Uri(
        scheme: 'ws',
        host: '127.0.0.1',
        port: port,
        path: '/v1/realtime',
        queryParameters: {'model': _repoQuant},
      );
      final socket = await WebSocket.connect(url.toString())
          .timeout(const Duration(seconds: 15));
      if (request != _startRequest) {
        await socket.close(WebSocketStatus.normalClosure);
        return false;
      }
      _socket = socket;
      _sessionReady = Completer<void>();
      _socketSubscription = socket.listen(
        _onSocketMessage,
        onError: (Object error, StackTrace stack) {
          AppLogger.error('S2S websocket failed: $error');
          if (_enabled) _onError?.call(error.toString());
          unawaited(stop());
        },
        onDone: () {
          if (_enabled) {
            AppLogger.error('S2S websocket closed unexpectedly');
            _onError?.call('The local speech model connection closed.');
            unawaited(stop());
          }
        },
      );
      _sendEvent({
        'type': 'session.update',
        'session': {
          'modalities': ['text', 'audio'],
          'instructions': _instructions,
          'voice': _voice,
          'input_audio_format': 'pcm16',
          'output_audio_format': 'pcm16',
          'turn_detection': null,
        },
      });
      await _sessionReady!.future.timeout(const Duration(seconds: 20));
      if (request != _startRequest) return false;

      final stream = await _recorder.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: _sampleRate,
          numChannels: 1,
          autoGain: true,
          echoCancel: true,
          noiseSuppress: true,
        ),
      );
      if (request != _startRequest) {
        await _recorder.stop();
        return false;
      }
      _enabled = true;
      _resetAudioState();
      _audioSubscription = stream.listen(
        _onAudioData,
        onError: (Object error, StackTrace stack) {
          AppLogger.error('S2S microphone stream failed: $error');
          if (_enabled) _onError?.call(error.toString());
          unawaited(stop());
        },
        onDone: () {
          if (_enabled) {
            _onError?.call('Microphone audio stream ended unexpectedly.');
            unawaited(stop());
          }
        },
      );
      onStateChanged();
      return true;
    } catch (error) {
      AppLogger.error('start local S2S voice failed: $error');
      await stop();
      onError(error.toString());
      return false;
    } finally {
      _starting = false;
      if (!_enabled) _onStateChanged?.call();
    }
  }

  void _onSocketMessage(dynamic rawMessage) {
    if (rawMessage is! String) return;
    try {
      final event = jsonDecode(rawMessage) as Map<String, dynamic>;
      final type = event['type']?.toString() ?? '';
      if (type == 'session.created' || type == 'session.updated') {
        if (_sessionReady != null && !_sessionReady!.isCompleted) {
          _sessionReady!.complete();
        }
        return;
      }
      if (type == 'error') {
        final error = event['error'];
        final message = error is Map
            ? error['message']?.toString()
            : error?.toString();
        _onError?.call(
          message ?? 'The speech model rejected the realtime session.',
        );
        return;
      }
      if (type == 'conversation.item.input_audio_transcription.completed' ||
          type == 'input_audio_transcription.completed' ||
          type == 'transcription.done') {
        final transcript =
            (event['transcript'] ?? event['text'])?.toString().trim() ?? '';
        if (transcript.isNotEmpty) _onUserTranscript?.call(transcript);
        return;
      }
      if (type == 'response.audio_transcript.delta' ||
          type == 'response.output_audio_transcript.delta' ||
          type == 'response.text.delta' ||
          type == 'response.output_text.delta') {
        final delta = event['delta']?.toString() ?? '';
        if (delta.isNotEmpty) {
          _receivedText = true;
          _onAssistantTextDelta?.call(delta);
        }
        return;
      }
      if (type == 'response.audio.delta' ||
          type == 'response.output_audio.delta') {
        final encoded = (event['delta'] ?? event['audio'])?.toString();
        if (encoded == null || encoded.isEmpty) return;
        _receivedAudio = true;
        _assistantSpeaking = true;
        _onStateChanged?.call();
        _playAudioDelta(base64Decode(encoded));
        return;
      }
      if (type == 'response.audio.done' ||
          type == 'response.output_audio.done') {
        _endAudioStream();
        return;
      }
      if (type == 'response.done' || type == 'response.completed') {
        if (!_receivedAudio) {
          _onError?.call(
            _receivedText
                ? 'This model produced text but no speech audio. Choose an S2S-compatible GGUF model.'
                : 'The model returned no speech output for this audio turn.',
          );
        }
        _responsePending = false;
        _assistantSpeaking = false;
        _endAudioStream();
        _onAssistantTurnEnded?.call();
        _onStateChanged?.call();
        _receivedAudio = false;
        _receivedText = false;
        return;
      }
      if (type == 'input_audio_buffer.speech_started') {
        _onStateChanged?.call();
      }
    } catch (error) {
      AppLogger.error('decode S2S event failed: $error');
    }
  }

  void _onAudioData(Uint8List bytes) {
    if (!_enabled) return;
    _pendingAudio.add(bytes);
    final data = _pendingAudio.takeBytes();
    var offset = 0;
    final frameBytes = _frameSamples * 2;
    while (offset + frameBytes <= data.length) {
      final frame = Uint8List.sublistView(data, offset, offset + frameBytes);
      offset += frameBytes;
      _processAudioFrame(frame);
    }
    if (offset < data.length) _pendingAudio.add(data.sublist(offset));
  }

  void _processAudioFrame(Uint8List frame) {
    var sumSquares = 0.0;
    final bytes = ByteData.sublistView(frame);
    for (var index = 0; index < frame.length; index += 2) {
      final sample = bytes.getInt16(index, Endian.little) / 32768.0;
      sumSquares += sample * sample;
    }
    final rms = math.sqrt(sumSquares / _frameSamples);
    final startThreshold = 0.018 - _sensitivity * 0.012;

    if (!_userSpeaking) {
      _preRoll.add(frame);
      if (_preRoll.length > _preRollFrames) _preRoll.removeAt(0);
      if (rms < startThreshold) return;

      if (_assistantSpeaking || _responsePending) {
        _cancelResponseForBargeIn();
      }
      _userSpeaking = true;
      _quietSamples = 0;
      _streamEnergy = 0;
      _onUserTurnStarted?.call('voice');
      for (final buffered in _preRoll) {
        _sendAudio(buffered);
      }
      _preRoll.clear();
      return;
    }

    _sendAudio(frame);
    if (rms >= startThreshold * 0.65) {
      _quietSamples = 0;
    } else {
      _quietSamples += _frameSamples;
    }
    if (_quietSamples >= _silenceSamplesToCommit) {
      _finishUserTurn();
    }
  }

  void _sendAudio(Uint8List frame) {
    _streamEnergy += frame.length;
    _sendEvent({
      'type': 'input_audio_buffer.append',
      'audio': base64Encode(frame),
    });
  }

  void _finishUserTurn() {
    _userSpeaking = false;
    _preRoll.clear();
    _quietSamples = 0;
    if (_streamEnergy == 0) return;
    _streamEnergy = 0;
    _sendEvent({'type': 'input_audio_buffer.commit'});
    _responsePending = true;
    _receivedAudio = false;
    _receivedText = false;
    _sendEvent({
      'type': 'response.create',
      'response': {
        'modalities': ['text', 'audio'],
      },
    });
  }

  void _cancelResponseForBargeIn() {
    if (!_responsePending && !_assistantSpeaking) return;
    _sendEvent({'type': 'response.cancel'});
    _sendEvent({'type': 'input_audio_buffer.clear'});
    _responsePending = false;
    _assistantSpeaking = false;
    _endAudioStream(cancel: true);
    _onAssistantTurnEnded?.call();
    _onStateChanged?.call();
  }

  void _playAudioDelta(Uint8List audio) {
    if (_outputSource == null) {
      _outputSource = _soloud.setBufferStream(
        maxBufferSizeDuration: const Duration(seconds: 20),
        bufferingType: BufferingType.released,
        bufferingTimeNeeds: 0.2,
        sampleRate: 24000,
        channels: Channels.mono,
        format: BufferType.s16le,
        autoDispose: true,
      );
      _outputHandle = _soloud.play(_outputSource!);
    }
    _soloud.addAudioDataStream(_outputSource!, audio);
  }

  void _endAudioStream({bool cancel = false}) {
    final source = _outputSource;
    final handle = _outputHandle;
    _outputSource = null;
    _outputHandle = null;
    if (source == null) return;
    if (cancel && handle != null) unawaited(_soloud.stop(handle));
    if (cancel) {
      unawaited(_soloud.disposeSource(source));
    } else {
      _soloud.setDataIsEnded(source);
    }
  }

  void _sendEvent(Map<String, dynamic> event) {
    final socket = _socket;
    if (socket == null || socket.readyState != WebSocket.open) return;
    socket.add(jsonEncode(event));
  }

  void _resetAudioState() {
    _preRoll.clear();
    _pendingAudio.clear();
    _quietSamples = 0;
    _streamEnergy = 0;
    _userSpeaking = false;
    _assistantSpeaking = false;
    _responsePending = false;
    _receivedAudio = false;
    _receivedText = false;
  }

  Future<void> stop() async {
    final cancelStartup = _starting;
    ++_startRequest;
    _enabled = false;
    _resetAudioState();
    await _audioSubscription?.cancel();
    _audioSubscription = null;
    if (await _recorder.isRecording()) {
      try {
        await _recorder.stop();
      } catch (error) {
        AppLogger.error('stop S2S microphone failed: $error');
      }
    }
    _endAudioStream(cancel: true);
    final socket = _socket;
    _socket = null;
    await _socketSubscription?.cancel();
    _socketSubscription = null;
    try {
      await socket?.close(WebSocketStatus.normalClosure);
    } catch (error) {
      AppLogger.error('close S2S websocket failed: $error');
    }
    _sessionReady = null;
    if (cancelStartup) await _server.kill();
    _onStateChanged?.call();
  }

  Future<void> dispose() async {
    await stop();
    await _recorder.dispose();
    await _server.kill();
    if (_soloud.isInitialized) {
      _soloud.deinit();
    }
  }
}
