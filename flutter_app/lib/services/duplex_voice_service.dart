import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:flutter_whisper_ggml/flutter_whisper.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../logger.dart';
import 'fluid_speech_service.dart';

class DuplexVoiceSettings {
  const DuplexVoiceSettings({
    this.mode = 'pipeline',
    this.asrEngine = 'whisper',
    this.provider = 'local',
    this.model = '',
    this.cloudProviderId = '',
    this.recognitionLocale = 'fr',
    this.ttsLocale = 'fr-FR',
    this.voice = '',
    this.rate = 0.48,
    this.whisperModel = 'large-v3-turbo-q5_0',
    this.fluidSpeechModel = 'fluid-speech-pro-q8_0',
    this.sensitivity = 0.5,
    this.s2sModelRepo = 'LiquidAI/LFM3-Omni-2B-GGUF',
    this.s2sQuantization = 'Q4_K_M',
    this.s2sVoice = 'female',
  });

  final String mode;
  final String asrEngine;
  final String provider;
  final String model;
  final String cloudProviderId;
  final String recognitionLocale;
  final String ttsLocale;
  final String voice;
  final double rate;
  final String whisperModel;
  final String fluidSpeechModel;
  final double sensitivity;
  final String s2sModelRepo;
  final String s2sQuantization;
  final String s2sVoice;

  DuplexVoiceSettings copyWith({
    String? mode,
    String? asrEngine,
    String? provider,
    String? model,
    String? cloudProviderId,
    String? recognitionLocale,
    String? ttsLocale,
    String? voice,
    double? rate,
    String? whisperModel,
    String? fluidSpeechModel,
    double? sensitivity,
    String? s2sModelRepo,
    String? s2sQuantization,
    String? s2sVoice,
  }) {
    return DuplexVoiceSettings(
      mode: mode ?? this.mode,
      asrEngine: asrEngine ?? this.asrEngine,
      provider: provider ?? this.provider,
      model: model ?? this.model,
      cloudProviderId: cloudProviderId ?? this.cloudProviderId,
      recognitionLocale: recognitionLocale ?? this.recognitionLocale,
      ttsLocale: ttsLocale ?? this.ttsLocale,
      voice: voice ?? this.voice,
      rate: rate ?? this.rate,
      whisperModel: whisperModel ?? this.whisperModel,
      fluidSpeechModel: fluidSpeechModel ?? this.fluidSpeechModel,
      sensitivity: sensitivity ?? this.sensitivity,
      s2sModelRepo: s2sModelRepo ?? this.s2sModelRepo,
      s2sQuantization: s2sQuantization ?? this.s2sQuantization,
      s2sVoice: s2sVoice ?? this.s2sVoice,
    );
  }

  Map<String, dynamic> toJson() => {
    'mode': mode,
    'asrEngine': asrEngine,
    'provider': provider,
    'model': model,
    'cloudProviderId': cloudProviderId,
    'recognitionLocale': recognitionLocale,
    'ttsLocale': ttsLocale,
    'voice': voice,
    'rate': rate,
    'whisperModel': whisperModel,
    'fluidSpeechModel': fluidSpeechModel,
    'sensitivity': sensitivity,
    's2sModelRepo': s2sModelRepo,
    's2sQuantization': s2sQuantization,
    's2sVoice': s2sVoice,
  };

  static DuplexVoiceSettings fromJson(Map<String, dynamic> json) {
    final storedLocale = json['recognitionLocale'] as String? ?? 'fr';
    return DuplexVoiceSettings(
      mode: json['mode'] == 's2s' ? 's2s' : 'pipeline',
      asrEngine: json['asrEngine'] == 'fluidSpeech' ? 'fluidSpeech' : 'whisper',
      provider: json['provider'] == 'cloud' ? 'cloud' : 'local',
      model: json['model'] as String? ?? '',
      cloudProviderId: json['cloudProviderId'] as String? ?? '',
      recognitionLocale: _whisperLanguage(storedLocale),
      ttsLocale: json['ttsLocale'] as String? ?? 'fr-FR',
      voice: json['voice'] as String? ?? '',
      rate: ((json['rate'] as num?)?.toDouble() ?? 0.48)
          .clamp(0.25, 0.75)
          .toDouble(),
      whisperModel: whisperModelById(
        json['whisperModel'] as String? ?? 'large-v3-turbo-q5_0',
      ).id,
      fluidSpeechModel: 'fluid-speech-pro-q8_0',
      sensitivity: ((json['sensitivity'] as num?)?.toDouble() ?? 0.5)
          .clamp(0.2, 0.9)
          .toDouble(),
      s2sModelRepo: _safeRepo(json['s2sModelRepo'] as String?),
      s2sQuantization: _safeQuantization(json['s2sQuantization'] as String?),
      s2sVoice: json['s2sVoice'] == 'male' ? 'male' : 'female',
    );
  }

  static DuplexVoiceSettings decode(String value) =>
      fromJson(jsonDecode(value) as Map<String, dynamic>);
}

String _safeRepo(String? repo) {
  final value = repo?.trim() ?? '';
  return RegExp(r'^[A-Za-z0-9._-]+/[A-Za-z0-9._-]+$').hasMatch(value)
      ? value
      : 'LiquidAI/LFM3-Omni-2B-GGUF';
}

String _safeQuantization(String? quantization) {
  const allowed = {'Q4_K_M', 'Q4_0', 'Q8_0', 'F16'};
  return quantization != null && allowed.contains(quantization)
      ? quantization
      : 'Q4_K_M';
}

String _whisperLanguage(String locale) {
  final language = locale.replaceAll('_', '-').split('-').first.toLowerCase();
  return const {'fr', 'en', 'es'}.contains(language) ? language : 'fr';
}

WhisperModel whisperModelById(String id) {
  return switch (id) {
    'small-q5_1' => WhisperModels.smallQ5_1,
    'medium-q5_0' => WhisperModels.mediumQ5_0,
    'large-v3-turbo-q5_0' => WhisperModels.largeV3TurboQ5_0,
    _ => WhisperModels.largeV3TurboQ5_0,
  };
}

class DuplexVoiceService {
  static const int _sampleRate = 16000;
  static const int _frameSize = 320;
  static const int _preRollSamples = 3200;
  static const int _minimumSpeechSamples = 4800;
  static const int _maximumSpeechSamples = _sampleRate * 24;
  static const int _silenceSamplesToFinish = _sampleRate * 8 ~/ 10;

  final AudioRecorder _recorder = AudioRecorder();
  final FlutterTts _tts = FlutterTts();
  final FluidSpeechService _fluidSpeech = FluidSpeechService();

  bool _enabled = false;
  bool _starting = false;
  bool _stopping = false;
  int _startRequest = 0;
  bool _listening = false;
  bool _speaking = false;
  int _outputGeneration = 0;
  int _quietSamples = 0;
  double _voiceStartThreshold = 0.012;
  int? _pendingLowByte;
  String _currentlySpoken = '';
  String _recentlySpoken = '';
  String _spokenResponse = '';
  String _cacheDirectory = '';
  String _recognitionLanguage = 'fr';
  String _recognitionEngine = 'whisper';
  List<double> _inputFrame = [];
  List<double> _preRoll = [];
  List<double> _speechSamples = [];
  FlutterWhisper? _whisper;
  String? _loadedModelId;
  String? _loadedAsrEngine;
  StreamSubscription<Uint8List>? _audioSubscription;
  Future<void> _speechQueue = Future<void>.value();
  Future<void> _transcriptionQueue = Future<void>.value();
  Future<void>? _modelPreparation;
  Timer? _echoExpireTimer;
  VoidCallback? _onStateChanged;
  ValueChanged<String>? _onError;
  VoidCallback? _onInterruption;
  ValueChanged<String>? _onTranscript;

  /// Répertoire personnalisé pour les modèles vocaux (défini via DownloadManager)
  String? _customModelDirectory;

  /// Chemin complet du fichier modèle Whisper (défini via DownloadManager)
  String? _customWhisperPath;

  bool get isEnabled => _enabled;
  bool get isListening => _listening;
  bool get isSpeaking => _speaking;
  String? get loadedModelId => _loadedModelId;

  /// Définit le répertoire personnalisé pour les modèles vocaux
  void setCustomModelDirectory(String? directory) {
    _customModelDirectory = directory;
  }

  /// Définit le chemin complet du fichier modèle Whisper
  void setWhisperModelPath(String? path) {
    _customWhisperPath = path;
  }

  /// Définit le chemin personnalisé pour le modèle Fluid Speech Pro
  void setFluidSpeechModelPath(String? path) {
    _fluidSpeech.setCustomModelPath(path);
  }
  String? get loadedAsrEngine => _loadedAsrEngine;
  String? get loadedAsrKey => _loadedModelId == null || _loadedAsrEngine == null
      ? null
      : '$_loadedAsrEngine:$_loadedModelId';

  Future<void> prepareModel(
    String engine,
    String modelId, {
    required ValueChanged<double> onProgress,
  }) async {
    final modelKey = engine == 'fluidSpeech'
        ? 'fluid-speech-pro-q8_0'
        : whisperModelById(modelId).id;
    while (true) {
      final isLoaded = engine == 'fluidSpeech'
          ? _fluidSpeech.isReady
          : _whisper != null;
      if (_loadedModelId == modelKey &&
          _loadedAsrEngine == engine &&
          isLoaded) {
        onProgress(1);
        return;
      }
      final activePreparation = _modelPreparation;
      if (activePreparation != null) {
        await activePreparation;
        continue;
      }
      final preparation = engine == 'fluidSpeech'
          ? _loadFluidSpeechModel(onProgress)
          : _loadWhisperModel(whisperModelById(modelId), onProgress);
      _modelPreparation = preparation;
      try {
        await preparation;
        return;
      } finally {
        if (identical(_modelPreparation, preparation)) {
          _modelPreparation = null;
        }
      }
    }
  }

  Future<void> _loadFluidSpeechModel(ValueChanged<double> onProgress) async {
    final previous = _whisper;
    await _fluidSpeech.prepare(onProgress: onProgress);
    _whisper = null;
    _loadedModelId = 'fluid-speech-pro-q8_0';
    _loadedAsrEngine = 'fluidSpeech';
    await previous?.dispose();
  }

  Future<void> releaseModels() async {
    final whisper = _whisper;
    _whisper = null;
    _loadedModelId = null;
    _loadedAsrEngine = null;
    await whisper?.dispose();
    await _fluidSpeech.stop();
  }

  Future<void> _loadWhisperModel(
    WhisperModel model,
    ValueChanged<double> onProgress,
  ) async {
    final FlutterWhisper nextWhisper;
    if (_customWhisperPath != null && File(_customWhisperPath!).existsSync()) {
      // Chargement direct depuis le fichier local (aucun téléchargement)
      nextWhisper = await FlutterWhisper.load(
        modelPath: _customWhisperPath!,
        config: const WhisperModelConfig(useGpu: false),
        onModelProgress: (progress) {
          onProgress(0.7 + progress / 100 * 0.3);
        },
      );
    } else {
      final directory = await _getModelDirectory();
      nextWhisper = await FlutterWhisper.loadModel(
        model: model,
        modelDirectory: directory,
        config: const WhisperModelConfig(useGpu: false),
        onDownloadProgress: (progress) {
          onProgress(progress.fraction * 0.7);
        },
        onModelProgress: (progress) {
          onProgress(0.7 + progress / 100 * 0.3);
        },
      );
    }
    final previous = _whisper;
    await _fluidSpeech.stop();
    _whisper = nextWhisper;
    _loadedModelId = model.id;
    _loadedAsrEngine = 'whisper';
    if (previous != null) await previous.dispose();
    onProgress(1);
  }

  Future<String> _getModelDirectory() async {
    if (_customModelDirectory != null) return _customModelDirectory!;
    if (_cacheDirectory.isNotEmpty) return _cacheDirectory;
    final support = await getApplicationSupportDirectory();
    _cacheDirectory = '${support.path}${Platform.pathSeparator}aura_whisper';
    return _cacheDirectory;
  }

  Future<List<Map<String, String>>> availableVoices() async {
    try {
      final result = await _tts.getVoices;
      if (result is! List) return const [];
      return result
          .whereType<Map>()
          .map(
            (voice) => {
              'name': voice['name']?.toString() ?? '',
              'locale': voice['locale']?.toString() ?? '',
            },
          )
          .where((voice) => voice['name']!.isNotEmpty)
          .toList();
    } catch (e) {
      AppLogger.error('load duplex voices failed: $e');
      return const [];
    }
  }

  Future<bool> start({
    required DuplexVoiceSettings settings,
    required ValueChanged<String> onTranscript,
    required VoidCallback onInterruption,
    required VoidCallback onStateChanged,
    required VoidCallback onUnavailable,
    required ValueChanged<String> onError,
    required ValueChanged<double> onModelProgress,
  }) async {
    AppLogger.info(
      '[Pipeline] Starting voice mode: engine=${settings.asrEngine}, '
      'model=${settings.asrEngine == 'fluidSpeech' ? settings.fluidSpeechModel : settings.whisperModel}, '
      'lang=${settings.recognitionLocale}, tts=${settings.ttsLocale}',
    );
    if (_enabled) {
      AppLogger.info('[Pipeline] Already enabled, returning true');
      return true;
    }
    if (_starting) {
      AppLogger.info('[Pipeline] Already starting, returning false');
      return false;
    }
    _starting = true;
    final startRequest = ++_startRequest;
    _onTranscript = onTranscript;
    _onInterruption = onInterruption;
    _onStateChanged = onStateChanged;
    _onError = onError;
    _recognitionLanguage = _whisperLanguage(settings.recognitionLocale);
    _voiceStartThreshold = 0.005 - settings.sensitivity * 0.003;
    _recognitionEngine = settings.asrEngine;

    try {
      AppLogger.info('[Pipeline] Checking recorder permission');
      if (!await _recorder.hasPermission()) {
        AppLogger.warn('[Pipeline] Recorder permission denied');
        onUnavailable();
        return false;
      }
      AppLogger.info('[Pipeline] Preparing ASR model...');
      await prepareModel(
        settings.asrEngine,
        settings.asrEngine == 'fluidSpeech'
            ? settings.fluidSpeechModel
            : settings.whisperModel,
        onProgress: onModelProgress,
      );
      AppLogger.info('[Pipeline] ASR model ready');
      if (startRequest != _startRequest) {
        await releaseModels();
        return false;
      }
      AppLogger.info('[Pipeline] Configuring TTS');
      await _tts.awaitSpeakCompletion(true);
      await _tts.setLanguage(settings.ttsLocale);
      await _tts.setSpeechRate(settings.rate);
      if (settings.voice.isNotEmpty) {
        await _tts.setVoice({
          'name': settings.voice,
          'locale': settings.ttsLocale,
        });
      }
      if (Platform.isIOS) {
        await _tts.setSharedInstance(true);
        await _tts.autoStopSharedSession(false);
      }
      if (startRequest != _startRequest) return false;

      AppLogger.info('[Pipeline] Starting microphone stream');
      final stream = await _recorder.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: _sampleRate,
          numChannels: 1,
        ),
      );
      if (startRequest != _startRequest) {
        await _recorder.stop();
        return false;
      }
      _enabled = true;
      _listening = true;
      _resetAudioBuffers();
      _audioSubscription = stream.listen(
        _onAudioData,
        onError: (Object error, StackTrace stack) {
          AppLogger.error('[Pipeline] Microphone stream failed: $error');
          if (_enabled) _onError?.call(error.toString());
          unawaited(stop());
        },
        onDone: () {
          if (_enabled) {
            AppLogger.warn('[Pipeline] Microphone stream ended unexpectedly');
            _onError?.call('Microphone audio stream ended unexpectedly.');
            unawaited(stop());
          }
        },
      );
      AppLogger.info('[Pipeline] Voice mode started successfully');
      onStateChanged();
      return true;
    } catch (e) {
      AppLogger.error('[Pipeline] Start failed: $e');
      await stop();
      onError(e.toString());
      return false;
    } finally {
      _starting = false;
    }
  }

  bool _firstAudioLogged = false;

  void _onAudioData(Uint8List bytes) {
    if (!_enabled) return;
    if (!_firstAudioLogged && bytes.isNotEmpty) {
      _firstAudioLogged = true;
      final preview = bytes.take(8).map((b) => b.toRadixString(16)).join(' ');
      AppLogger.info(
        '[Pipeline] First audio bytes received: ${bytes.length}, preview=[$preview]',
      );
    }
    var index = 0;
    if (_pendingLowByte != null && bytes.isNotEmpty) {
      var sample = _pendingLowByte! | (bytes[0] << 8);
      if (sample >= 0x8000) sample -= 0x10000;
      _appendNormalizedSample(sample / 32768.0);
      _pendingLowByte = null;
      index = 1;
    }
    for (; index + 1 < bytes.length; index += 2) {
      final sample = ByteData.sublistView(
        bytes,
        index,
        index + 2,
      ).getInt16(0, Endian.little);
      _appendNormalizedSample(sample / 32768.0);
    }
    if (index < bytes.length) _pendingLowByte = bytes[index];
  }

  int _energyLogCounter = 0;

  void _appendNormalizedSample(double sample) {
    _inputFrame.add(sample);
    if (_inputFrame.length < _frameSize) return;

    final frame = _inputFrame;
    _inputFrame = [];
    final energy = math.sqrt(
      frame.fold<double>(0, (sum, sample) => sum + sample * sample) /
          frame.length,
    );
    _preRoll.addAll(frame);
    if (_preRoll.length > _preRollSamples) {
      _preRoll.removeRange(0, _preRoll.length - _preRollSamples);
    }

    // Log d'énergie toutes les ~2s pour diagnostiquer la détection vocale
    _energyLogCounter++;
    if (_energyLogCounter >= 100) {
      _energyLogCounter = 0;
      AppLogger.info(
        '[Pipeline] audio energy=${energy.toStringAsFixed(4)} '
        'threshold=${_voiceStartThreshold.toStringAsFixed(4)} '
        'speechSamples=${_speechSamples.length}',
      );
    }

    if (_speechSamples.isEmpty) {
      if (energy >= _voiceStartThreshold) {
        AppLogger.info('[Pipeline] Speech started (energy=${energy.toStringAsFixed(4)})');
        _speechSamples = _speaking
            ? List<double>.of(frame)
            : List<double>.of(_preRoll);
        _quietSamples = 0;
      }
      return;
    }

    _speechSamples.addAll(frame);
    if (energy >= _voiceStartThreshold * 0.65) {
      _quietSamples = 0;
    } else {
      _quietSamples += frame.length;
    }

    if (_quietSamples >= _silenceSamplesToFinish ||
        _speechSamples.length >= _maximumSpeechSamples) {
      _finishSpeechSegment();
    }
  }

  void _finishSpeechSegment() {
    if (_speechSamples.length < _minimumSpeechSamples) {
      _resetAudioBuffers();
      return;
    }

    final end = math.max(0, _speechSamples.length - _quietSamples);
    final samples = Float32List.fromList(_speechSamples.sublist(0, end));
    AppLogger.info(
      '[Pipeline] Speech segment captured: ${(samples.length / _sampleRate).toStringAsFixed(1)}s, transcribing',
    );
    _resetAudioBuffers();
    _transcriptionQueue = _transcriptionQueue.then((_) => _transcribe(samples));
  }

  void _resetAudioBuffers() {
    _inputFrame = [];
    _preRoll = [];
    _speechSamples = [];
    _quietSamples = 0;
    _pendingLowByte = null;
  }

  Future<void> _transcribe(Float32List samples) async {
    final whisper = _whisper;
    if (!_enabled || (_recognitionEngine == 'whisper' && whisper == null)) {
      return;
    }
    try {
      AppLogger.info(
        '[Pipeline] Transcribing with ${_recognitionEngine == 'fluidSpeech' ? 'Fluid Speech Pro' : 'Whisper'}',
      );
      final text = _recognitionEngine == 'fluidSpeech'
          ? (await _fluidSpeech.transcribe(samples)).trim()
          : (await whisper!.transcribe(
              samples,
              config: WhisperTranscribeConfig(
                language: _recognitionLanguage,
                threads: math.min(
                  4,
                  math.max(1, Platform.numberOfProcessors - 1),
                ),
                noContext: true,
                initialPrompt: _recognitionLanguage == 'fr'
                    ? 'Transcription en français, ponctuation naturelle.'
                    : null,
              ),
            )).text.trim();
      if (!_enabled || text.isEmpty || _isEcho(text)) {
        AppLogger.info('[Pipeline] Transcription empty or echo, ignored');
        return;
      }
      AppLogger.info('[Pipeline] Transcript: $text');
      if (_speaking) {
        _onInterruption?.call();
        await interruptOutput();
      }
      _onTranscript?.call(text);
    } catch (e) {
      AppLogger.error('[Pipeline] Transcription failed: $e');
      if (_enabled) _onError?.call(e.toString());
    }
  }

  bool _isEcho(String transcript) {
    final heard = _normalize(transcript);
    if (heard.length < 8) return false;
    final reference = _normalize(
      '$_currentlySpoken $_recentlySpoken $_spokenResponse',
    );
    if (reference.isEmpty) return false;
    if (reference.contains(heard)) return true;

    final words = transcript.toLowerCase().split(RegExp(r'\s+')).toSet();
    final referenceWords = '$_currentlySpoken $_recentlySpoken $_spokenResponse'
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .toSet();
    final overlap = words.intersection(referenceWords).length;
    return words.length >= 4 && overlap / words.length >= 0.8;
  }

  String _normalize(String value) =>
      value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9à-ÿ]+'), '');

  void addResponseDelta(String delta) {
    if (!_enabled || delta.isEmpty) return;
    _spokenResponse += delta;
    _pendingText += delta;
    final boundaryPattern = RegExp(r'[.!?。！？\n]');
    while (true) {
      final boundary = boundaryPattern.firstMatch(_pendingText);
      if (boundary == null) return;
      final text = _pendingText.substring(0, boundary.end).trim();
      _pendingText = _pendingText.substring(boundary.end);
      _enqueueSpeech(text);
    }
  }

  String _pendingText = '';

  void addResponseText(String text) {
    addResponseDelta(text);
  }

  void _enqueueSpeech(String text) {
    if (text.isEmpty) return;
    final generation = _outputGeneration;
    _speechQueue = _speechQueue.then((_) async {
      if (!_enabled || generation != _outputGeneration) return;
      _currentlySpoken = text;
      _speaking = true;
      _onStateChanged?.call();
      try {
        await _tts.speak(text);
        _recentlySpoken = text;
        _echoExpireTimer?.cancel();
        _echoExpireTimer = Timer(
          const Duration(seconds: 5),
          () => _recentlySpoken = '',
        );
      } catch (e) {
        AppLogger.error('duplex TTS failed: $e');
        _onError?.call(e.toString());
      } finally {
        if (generation == _outputGeneration) {
          _currentlySpoken = '';
          _speaking = false;
          _onStateChanged?.call();
        }
      }
    });
  }

  Future<void> finishResponse() async {
    if (!_enabled) return;
    final rest = _pendingText.trim();
    _pendingText = '';
    _enqueueSpeech(rest);
    await _speechQueue;
    _spokenResponse = '';
  }

  Future<void> interruptOutput() async {
    AppLogger.info('[Pipeline] interruptOutput: begin (speaking=$_speaking)');
    _outputGeneration++;
    _pendingText = '';
    _spokenResponse = '';
    // N'arrête le TTS que s'il parle réellement (flutter_tts.stop() peut
    // planter nativement s'il est appelé alors qu'aucune parole n'est en cours).
    if (_speaking || _currentlySpoken.isNotEmpty) {
      try {
        await _tts.stop();
        AppLogger.info('[Pipeline] interruptOutput: tts stopped');
      } catch (e) {
        AppLogger.error('stop duplex TTS failed: $e');
      }
    } else {
      AppLogger.info('[Pipeline] interruptOutput: tts not speaking, skip stop');
    }
    _currentlySpoken = '';
    _speaking = false;
    AppLogger.info('[Pipeline] interruptOutput: notifying state');
    _onStateChanged?.call();
    AppLogger.info('[Pipeline] interruptOutput: done');
  }

  Future<void> stop() async {
    if (_stopping) {
      AppLogger.info('[Pipeline] stop() already stopping, skip');
      return;
    }
    _stopping = true;
    AppLogger.info('[Pipeline] stop() begin');
    ++_startRequest;
    _enabled = false;
    _echoExpireTimer?.cancel();
    AppLogger.info('[Pipeline] stop() cancelling audio subscription');
    try {
      await _audioSubscription?.cancel();
    } catch (e) {
      AppLogger.error('cancel duplex audio subscription failed: $e');
    }
    _audioSubscription = null;
    // Laisse le callback natif du micro se terminer avant d'arrêter le recorder
    // (évite un crash natif du plugin record sur Windows).
    await Future.delayed(const Duration(milliseconds: 150));
    AppLogger.info('[Pipeline] stop() stopping recorder');
    try {
      if (await _recorder.isRecording()) {
        await _recorder.stop();
      }
    } catch (e) {
      AppLogger.error('stop duplex recorder failed: $e');
    }
    AppLogger.info('[Pipeline] stop() recorder stopped');
    if (Platform.isIOS) {
      try {
        await _tts.autoStopSharedSession(true);
        await _tts.setSharedInstance(false);
      } catch (e) {
        AppLogger.error('restore duplex iOS audio session failed: $e');
      }
    }
    _listening = false;
    _resetAudioBuffers();
    _pendingText = '';
    _spokenResponse = '';
    final whisper = _whisper;
    if (whisper != null) {
      // Attend la fin d'une éventuelle transcription en cours avant d'annuler
      // (annuler pendant une transcription native peut planter whisper.cpp).
      AppLogger.info('[Pipeline] stop() awaiting transcription queue');
      try {
        await _transcriptionQueue.timeout(const Duration(seconds: 3));
      } catch (_) {}
      AppLogger.info('[Pipeline] stop() cancelling whisper');
      try {
        whisper.cancel();
      } catch (e) {
        AppLogger.error('cancel duplex whisper failed: $e');
      }
      AppLogger.info('[Pipeline] stop() whisper cancelled');
    }
    AppLogger.info('[Pipeline] stop() interrupting output');
    await interruptOutput();
    AppLogger.info('[Pipeline] stop() done');
    _stopping = false;
    _onStateChanged?.call();
  }

  Future<void> dispose() async {
    await stop();
    await _recorder.dispose();
    await releaseModels();
    await _fluidSpeech.dispose();
  }
}
