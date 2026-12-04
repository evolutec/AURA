import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:record/record.dart';

import '../core/orchestrator.dart';
import '../logger.dart';
import 'voice/agent_manager.dart';
import 'voice/asr_engine.dart';
import 'voice/audio_gateway.dart';
import 'voice/core_llm.dart';
import 'voice/kokoro_tts_engine.dart';
import 'voice/lfm3_asr_engine.dart';
import 'voice/lfm3_tts_engine.dart';
import 'voice/llm_core.dart';
import 'voice/model_registry.dart';
import 'voice/response_composer.dart';
import 'voice/tts_engine.dart';
import 'voice/tts_player.dart';
import 'voice/voice_events.dart';
import 'voice/whisper_asr_engine.dart';

/// Service du mode vocal et de la dictée.
///
/// Capture micro : `record` (fonctionne sur Windows/Android/Linux).
/// ASR : LFM3-Omni natif via runtime `llama-tts` (`orchestrator.transcribe`).
/// Raisonnement : LFM3-Omni via llama-server (géré par main.dart).
/// Synthèse : TTS LFM3-Omni (`synthesize`) si runtime présent, sinon `flutter_tts`.
///
/// Deux usages distincts :
/// - Mode vocal : boucle continue (VAD → ASR → callback transcript).
/// - Dictée prompt : `captureOnce()` capture un segment et renvoie le texte.
class VoiceSidecarService {
  VoiceSidecarService();

  ModelOrchestrator? _orchestrator;

  bool _enabled = false;
  bool _listening = false;
  bool _speaking = false;
  String? _lastError;

  ValueChanged<String>? _onTranscript;
  VoidCallback? _onInterruption;
  VoidCallback? _onStateChanged;
  ValueChanged<String>? _onError;
  ValueChanged<bool>? _onListeningChanged;
  ValueChanged<bool>? _onSpeakingChanged;

  String _whisperModel = 'small';
  String _ttsVoice = 'female';
  String _ttsLang = 'fr';
  double _vadThreshold = 0.5;
  bool _bargeInEnabled = true;
  bool _echoCancel = true;
  String _llmModel = '';
  String _systemPrompt =
      'Tu es un assistant vocal. Réponds naturellement et brièvement.';

  final TurnManager turns = TurnManager(sessionId: 'aura');
  late final EventBus bus = EventBus(turnManager: turns);
  final ConversationStateMachine state = ConversationStateMachine();

  final AudioRecorder _recorder = AudioRecorder();
  StreamSubscription<Uint8List>? _micSub;
  FlutterTts? _tts;
  bool _flutterTtsUsed = false;

  // Binaires llama (localisés au démarrage)
  String? _ttsBin;
  String? _asrBin;
  String _modelPath = '';
  String _mmprojPath = '';
  String _modelsDir = '';
  String _recognitionLang = 'fr';
  String _asrEnginePref = 'auto';
  AsrRouter? _asrRouter;
  String _ttsEnginePref = 'auto';
  double _ttsSpeed = 1.0;
  TtsRouter? _ttsRouter;
  TtsPlayer? _ttsPlayer;
  TtsSignal? _ttsSignal;
  AgentManager? _agents;
  ResponseComposer? _composer;
  ModelRegistry? _coreRegistry;
  CoreLlm? _coreLlm;

  bool _speechActive = false;
  int _silenceChunks = 0;
  final VadGate _vad = VadGate();
  final List<int> _pcmBuffer = [];
  final Set<Future<void>> _pendingTranscriptions = {};

  // Pour captureOnce (dictée)
  Completer<String?>? _captureCompleter;

  bool get isEnabled => _enabled;
  bool get isListening => _listening;
  bool get isSpeaking => _speaking;
  String? get lastError => _lastError;

  ModelOrchestrator get _orch {
    if (_orchestrator == null) {
      _orchestrator = auraOrchestrator ?? ModelOrchestrator.create();
    }
    return _orchestrator!;
  }

  /// ASR LFM3 disponible (runtime llama-tts branché) ?
  bool get asrAvailable => _orch.audioAvailable();

  /// Nom du moteur ASR résolu (whisper.cpp / lfm3-omni / none).
  String get asrEngineName => _asrRouter?.resolve()?.name ?? 'none';

  /// Nom du moteur TTS résolu (kokoro / lfm3-omni / none).
  String get ttsEngineName => _ttsRouter?.resolve()?.name ?? 'none';

  /// Agent Manager (registre + exécution) — Phase 5.
  AgentManager? get agents => _agents;

  /// Response Composer — Phase 5.
  ResponseComposer? get composer => _composer;

  /// Registre des modèles Core (locaux + distants) — Phase 6.
  ModelRegistry? get coreRegistry => _coreRegistry;

  /// Core LLM interchangeable — Phase 6.
  CoreLlm? get coreLlm => _coreLlm;

  /// Sélectionne le modèle Core actif (null = défaut orchestrateur).
  void selectCore(String? modelId) {
    _coreLlm?.selectCore(modelId);
    if (modelId != null) _coreRegistry?.setLoaded(modelId, true);
    AppLogger.info('[VoiceSidecar] Core selected: ${modelId ?? 'default'}');
  }

  void _onAgentTask(AgentTask t) {
    final type = switch (t.status) {
      AgentTaskStatus.pending => VoiceEventType.agentTaskCreated,
      AgentTaskStatus.running => VoiceEventType.agentTaskProgress,
      AgentTaskStatus.completed => VoiceEventType.agentTaskCompleted,
      AgentTaskStatus.cancelled => VoiceEventType.agentTaskCancelled,
      AgentTaskStatus.failed => VoiceEventType.agentTaskCompleted,
    };
    _emit(
      type,
      taskId: t.id,
      data: {
        'agent': t.agent,
        'status': t.status.name,
        'result': t.result,
        'error': t.error,
      },
    );
  }

  /// Délègue une entrée à des agents (parallèle par défaut) et renvoie les tâches.
  Future<List<AgentTask>> delegate(
    String input, {
    List<String> agents = const [],
    bool parallel = true,
  }) async {
    final m = _agents;
    if (m == null || input.trim().isEmpty) return [];
    final names = agents.isEmpty ? const ['all'] : agents;
    final tasks = [for (final a in names) m.createTask(a, input)];
    return parallel ? m.runParallel(tasks) : m.runSequential(tasks);
  }

  TtsOptions _ttsOptions() => TtsOptions(
        voice: _ttsVoice,
        language: _ttsLang,
        speed: _ttsSpeed,
      );

  List<TtsEngine> _buildTtsEngines() {
    final kokoro = KokoroTtsEngine(modelsDir: _modelsDir, voice: 'ff_siwis');
    final lfm3 = Lfm3TtsEngine(modelsDir: _modelsDir);
    switch (_ttsEnginePref) {
      case 'kokoro':
        return [kokoro, lfm3];
      case 'lfm3':
        return [lfm3, kokoro];
      default:
        return [kokoro, lfm3];
    }
  }

  List<AsrEngine> _buildAsrEngines() {
    final whisper = WhisperAsrEngine(
      modelsDir: _modelsDir,
      modelSize: _whisperModel,
    );
    final lfm3 = Lfm3AsrEngine(modelsDir: _modelsDir, language: _recognitionLang);
    switch (_asrEnginePref) {
      case 'whisper':
        return [whisper, lfm3];
      case 'lfm3':
        return [lfm3, whisper];
      default:
        return [whisper, lfm3];
    }
  }

  Future<bool> start({
    required String modelsDir,
    required ValueChanged<String> onTranscript,
    required VoidCallback onInterruption,
    required VoidCallback onStateChanged,
    required ValueChanged<String> onError,
    ValueChanged<bool>? onListeningChanged,
    ValueChanged<bool>? onSpeakingChanged,
    String? whisperModel,
    String? ttsVoice,
    String? ttsLang,
    double? vadThreshold,
    bool? bargeInEnabled,
    String? llmModel,
    String? systemPrompt,
    String? recognitionLanguage,
    String? asrEngine,
    String? ttsEngine,
    double? ttsSpeed,
    bool? echoCancellation,
    CoreConfig? coreConfig,
  }) async {
    if (_enabled) return true;

    _onTranscript = onTranscript;
    _onInterruption = onInterruption;
    _onStateChanged = onStateChanged;
    _onError = onError;
    _onListeningChanged = onListeningChanged;
    _onSpeakingChanged = onSpeakingChanged;

    if (whisperModel != null) _whisperModel = whisperModel;
    if (ttsVoice != null) _ttsVoice = ttsVoice;
    if (ttsLang != null) _ttsLang = ttsLang;
    if (vadThreshold != null) _vadThreshold = vadThreshold;
    if (bargeInEnabled != null) _bargeInEnabled = bargeInEnabled;
    if (llmModel != null) _llmModel = llmModel;
    if (systemPrompt != null) _systemPrompt = systemPrompt;
    if (recognitionLanguage != null) _recognitionLang = recognitionLanguage;
    if (asrEngine != null) _asrEnginePref = asrEngine;
    if (ttsEngine != null) _ttsEnginePref = ttsEngine;
    if (ttsSpeed != null) _ttsSpeed = ttsSpeed;
    if (echoCancellation != null) _echoCancel = echoCancellation;

    try {
      _orchestrator = auraOrchestrator ?? ModelOrchestrator.create();
      _tts ??= FlutterTts();
      await _tts!.setLanguage(_ttsLang);
      await _tts!.awaitSpeakCompletion(true);
      await _pickBestVoice();
      _modelPath = '$modelsDir${Platform.pathSeparator}lfm3-omni.gguf';
      _mmprojPath = '$modelsDir${Platform.pathSeparator}lfm3-omni-mmproj.gguf';
      _modelsDir = modelsDir;
      _asrRouter = AsrRouter(engines: _buildAsrEngines());
      AppLogger.info(
        '[VoiceSidecar] ASR engine=${_asrRouter?.resolve()?.name ?? 'none'} '
        '(pref=$_asrEnginePref)',
      );
      _ttsPlayer ??= WavAudioPlayer();
      _ttsRouter = TtsRouter(engines: _buildTtsEngines());
      AppLogger.info(
        '[VoiceSidecar] TTS engine=${_ttsRouter?.resolve()?.name ?? 'none'} '
        '(pref=$_ttsEnginePref)',
      );
      _composer = ResponseComposer();
      _coreRegistry = ModelRegistry();
      try {
        final dir = Directory(modelsDir);
        if (dir.existsSync()) {
          for (final f in dir.listSync().whereType<File>()) {
            final p = f.path.toLowerCase();
            if (p.endsWith('.gguf') && !p.contains('mmproj')) {
              final id = f.uri.pathSegments.last;
              _coreRegistry!.register(ModelInfo(id: id, name: id));
            }
          }
        }
      } catch (_) {}
      if (_llmModel.isNotEmpty) {
        _coreRegistry!.register(ModelInfo(id: _llmModel, name: _llmModel));
      }
      _coreLlm = CoreLlm(
        registry: _coreRegistry,
        config: coreConfig ?? const CoreConfig(),
        delegate: FunctionLlm((msgs,
            {tools = const [],
            options = const LlmOptions(),
            signal}) async {
          if (signal?.cancelled == true) return '';
          final prompt = msgs.isNotEmpty ? (msgs.last['content'] ?? '') : '';
          return _orch.query(prompt);
        }),
      );
      if (_llmModel.isNotEmpty) _coreLlm!.selectCore(_llmModel);
      AppLogger.info(
        '[VoiceSidecar] Core models=${_coreRegistry!.listModels().length} '
        'active=${_coreLlm!.activeCoreId ?? 'none'}',
      );
      _agents = AgentManager(
        maxConcurrency: (coreConfig ?? const CoreConfig()).concurrency,
        executor: (agent, input, {spec, context, signal}) async {
          if (signal?.cancelled == true) return '';
          final target = (spec?.model != null && spec!.model!.isNotEmpty)
              ? spec.model!
              : agent;
          final names =
              (target == 'all' || target.isEmpty) ? const <String>[] : [target];
          return _orch.queryDelegated(input, names);
        },
        onTask: _onAgentTask,
      );
      _ttsBin = _findBin(modelsDir, const ['llama-tts.exe', 'llama-tts']);
      _asrBin = _findBin(modelsDir, const [
        'llama-mtmd-cli.exe',
        'llama-cli.exe',
        'llama.exe',
      ]);
      if (!await _recorder.hasPermission()) {
        throw StateError('Permission micro refusée');
      }
      await _startMic();
      _enabled = true;
      _listening = true;
      state.reset();
      _vad.reset();
      _notifyListeningChanged(true);
      _notifyStateChanged();
      AppLogger.info('[VoiceSidecar] Started (ASR LFM3=${asrAvailable})');
      _onTranscript?.call('');
      return true;
    } catch (e) {
      _lastError = e.toString();
      _onError?.call(e.toString());
      _enabled = false;
      return false;
    }
  }

  Future<void> _startMic() async {
    final stream = await _recorder.startStream(
      RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: 16000,
        numChannels: 1,
        echoCancel: _echoCancel,
      ),
    );
    _micSub = stream.listen(
      _onMicChunk,
      onError: (e) {
        _lastError = e.toString();
        _onError?.call(e.toString());
      },
    );
  }

  int _chunkCount = 0;
  double _segmentPeak = 0;

  void _onMicChunk(Uint8List chunk) {
    if (!_enabled && _captureCompleter == null) return;
    _chunkCount++;
    if (_chunkCount == 1) {
      AppLogger.info('[VoiceSidecar] first mic chunk: ${chunk.length} bytes');
    }
    final rms = _rms(chunk);
    final baseThreshold = 0.01 + _vadThreshold * 0.05;
    _vad.configure(VadConfig(
      threshold: baseThreshold,
      silenceChunks: 12,
      minPeak: 0.013,
    ));
    if (_chunkCount % 50 == 0) {
      AppLogger.info(
        '[VoiceSidecar] rms=${rms.toStringAsFixed(4)} thr=${baseThreshold.toStringAsFixed(4)} chunks=$_chunkCount',
      );
    }

    final wasSpeech = _vad.phase == VadPhase.speech;
    final ev = _vad.process(rms);

    if (ev != null && ev.started) {
      _pcmBuffer.clear();
      _pcmBuffer.addAll(chunk);
      _segmentPeak = 0;
      _speechActive = true;
      _silenceChunks = 0;
      turns.beginTurn();
      state.set(listening: true, transcribing: false);
      _emit(VoiceEventType.vadSpeechStarted);
      _emit(VoiceEventType.audioInput, data: {'bytes': chunk.length});
      AppLogger.info('[VoiceSidecar] speech start');
      if (_bargeInEnabled && _speaking) {
        _emit(VoiceEventType.bargeIn);
        unawaited(interrupt());
      }
      return;
    }

    if (wasSpeech) _pcmBuffer.addAll(chunk);

    if (ev != null && !ev.started) {
      _speechActive = false;
      _silenceChunks = 0;
      _segmentPeak = ev.peak;
      _emit(VoiceEventType.vadSpeechEnded,
          data: {'bytes': _pcmBuffer.length});
      AppLogger.info(
        '[VoiceSidecar] segment end (${_pcmBuffer.length} bytes)',
      );
      if (_captureCompleter != null) {
        unawaited(_finishCapture());
      } else if (_enabled) {
        if (_bargeInEnabled && _speaking) {
          _emit(VoiceEventType.bargeIn);
          unawaited(interrupt());
        }
        _scheduleTranscription();
      }
    }
  }

  void _scheduleTranscription() {
    final pending = _transcribeSegment();
    _pendingTranscriptions.add(pending);
    pending.whenComplete(() => _pendingTranscriptions.remove(pending));
  }

  Future<void> _transcribeSegment() async {
    final pcm = _pcmBuffer.toList();
    _pcmBuffer.clear();
    final peak = _segmentPeak;
    if (pcm.length < 16000 || peak < 0.013) {
      AppLogger.info(
        '[VoiceSidecar] segment ignored (${pcm.length} bytes, peak=${peak.toStringAsFixed(4)})',
      );
      return;
    }
    final f32 = _toF32(pcm);
    _listening = false;
    state.set(listening: false, transcribing: true);
    _notifyListeningChanged(false);
    AppLogger.info('[VoiceSidecar] transcribing ${f32.length} samples...');
    try {
      var text = _cleanTranscript(await transcribe(f32));
      final lower = text.toLowerCase().replaceAll(RegExp(r'[^a-zà-ÿ ]'), '').trim();
      if (peak < 0.03 &&
          const {'merci', 'merci beaucoup', 'sous-titres', 'thank you'}
              .contains(lower)) {
        text = '';
      }
      AppLogger.info(
        '[VoiceSidecar] ASR result: ${text.isEmpty ? '(empty)' : text}',
      );
      _emit(VoiceEventType.asrFinal, data: {'text': text});
      if (text.trim().isNotEmpty) {
        state.set(transcribing: false);
        _emit(VoiceEventType.conversationInput, data: {'text': text});
        _onTranscript?.call(text);
        _notifyStateChanged();
      } else if (!asrAvailable) {
        _onError?.call(
          'Reconnaissance vocale indisponible : fournissez llama-tts.exe dans modelsDir',
        );
      }
    } finally {
      _listening = _enabled;
      state.set(transcribing: false, listening: _listening);
      _notifyListeningChanged(_listening);
      _notifyStateChanged();
    }
  }

  String _cleanTranscript(String text) {
    var cleaned = text
        .replaceAll(RegExp(r'<think>.*?</think>', dotAll: true), '')
        .replaceAll('<|audio_start|>', '')
        .trim();
    if (cleaned.isEmpty ||
        cleaned == '1' ||
        cleaned.contains('Perform ASR') ||
        cleaned.contains('<tool_call>')) {
      return '';
    }
    return cleaned;
  }

  /// Dictée : capture un segment puis renvoie le texte (ou null).
  Future<String?> captureOnce() async {
    if (_captureCompleter != null) return null;
    if (!await _recorder.hasPermission()) {
      _onError?.call('Permission micro refusée');
      return null;
    }
    _captureCompleter = Completer<String?>();
    _pcmBuffer.clear();
    _speechActive = false;
    _silenceChunks = 0;
    if (_micSub == null) await _startMic();
    // Sécurité : timeout 15 s.
    return _captureCompleter!.future.timeout(
      const Duration(seconds: 15),
      onTimeout: () {
        _captureCompleter = null;
        return null;
      },
    );
  }

  Future<void> _finishCapture() async {
    final c = _captureCompleter;
    _captureCompleter = null;
    final pcm = _pcmBuffer.toList();
    _pcmBuffer.clear();
    String? result;
    if (pcm.length >= 1600) {
      try {
        final text = await transcribe(_toF32(pcm));
        result = text.trim().isEmpty ? null : text;
      } catch (e) {
        _lastError = e.toString();
        _onError?.call(e.toString());
      }
    }
    c?.complete(result);
    // Libère le micro si le mode vocal n'est pas actif.
    if (!_enabled) {
      await _micSub?.cancel();
      _micSub = null;
      try {
        await _recorder.stop();
      } catch (_) {}
      _listening = false;
      _notifyListeningChanged(false);
    }
  }

  Float32List _toF32(List<int> pcm) {
    final f32 = Float32List(pcm.length ~/ 2);
    for (var i = 0; i + 1 < pcm.length; i += 2) {
      final v = (pcm[i] & 0xFF) | ((pcm[i + 1] & 0xFF) << 8);
      final s = v >= 32768 ? v - 65536 : v;
      f32[i ~/ 2] = s / 32768.0;
    }
    return f32;
  }

  double _rms(Uint8List chunk) {
    if (chunk.length < 2) return 0;
    var sum = 0.0;
    var n = 0;
    for (var i = 0; i + 1 < chunk.length; i += 2) {
      final v = chunk[i] | (chunk[i + 1] << 8);
      final s = v >= 32768 ? v - 65536 : v;
      final c = s / 32768.0;
      sum += c * c;
      n++;
    }
    if (n == 0) return 0;
    return sqrt(sum / n);
  }

  Future<String> query(String text) async {
    try {
      return _orch.query(text);
    } catch (e) {
      _lastError = e.toString();
      _onError?.call(e.toString());
      return '';
    }
  }

  Future<String> queryDelegated(
    String text, {
    List<String> specialists = const [],
  }) async {
    try {
      return _orch.queryDelegated(text, specialists);
    } catch (e) {
      _lastError = e.toString();
      _onError?.call(e.toString());
      return '';
    }
  }

  Future<void> _pickBestVoice() async {
    try {
      final voices = await _tts!.getVoices;
      if (voices is! List) return;
      Map<String, String>? best;
      var bestScore = -1;
      for (final v in voices) {
        if (v is! Map) continue;
        final name = (v['name'] ?? '').toString();
        final locale = (v['locale'] ?? '').toString().toLowerCase();
        if (!locale.startsWith(_ttsLang.toLowerCase())) continue;
        final n = name.toLowerCase();
        var score = 0;
        if (n.contains('natural')) score += 4;
        if (n.contains('neural')) score += 3;
        if (n.contains('online')) score += 2;
        if (score > bestScore) {
          bestScore = score;
          best = {'name': name, 'locale': (v['locale'] ?? '').toString()};
        }
      }
      if (best != null) {
        await _tts!.setVoice(best);
        AppLogger.info('[VoiceSidecar] TTS voice: ${best['name']}');
      }
    } catch (_) {}
  }

  Future<void> _speakChain = Future.value();
  int _speakPending = 0;
  int _speakGen = 0;

  Future<void> speak(String text) {
    if (text.trim().isEmpty) return Future.value();
    final gen = _speakGen;
    _speakPending++;
    if (!_speaking) {
      _speaking = true;
      state.set(speaking: true);
      _notifySpeakingChanged(true);
    }
    _emit(VoiceEventType.ttsRequest, data: {'text': text});
    final next = _speakChain.then((_) async {
      if (gen != _speakGen) return;
      final router = _ttsRouter;
      final player = _ttsPlayer;
      if (router != null && router.hasEngine && player != null) {
        final signal = TtsSignal();
        _ttsSignal = signal;
        try {
          final chunks = await router.synthesize(
            text,
            options: _ttsOptions(),
            signal: signal,
          );
          for (final c in chunks) {
            if (gen != _speakGen || signal.cancelled) break;
            await player.play(c);
          }
          return;
        } catch (e) {
          AppLogger.error('[VoiceSidecar] tts router failed: $e');
        } finally {
          if (identical(_ttsSignal, signal)) _ttsSignal = null;
        }
      }
      try {
        _flutterTtsUsed = true;
        await _tts?.speak(text);
      } catch (e) {
        AppLogger.error('[VoiceSidecar] flutter_tts failed: $e');
      }
    });
    _speakChain = next.whenComplete(() {
      _speakPending--;
      if (_speakPending <= 0 && gen == _speakGen) {
        _speakPending = 0;
        _speaking = false;
        state.set(speaking: false);
        _notifySpeakingChanged(false);
      }
    });
    return next;
  }

  /// Exécute llama-tts et renvoie les octets WAV (24 kHz).
  Future<List<int>?> _runTts(String text) async {
    final outPath = _tempPath('aura_tts');
    final args = <String>[
      '-m',
      _modelPath,
      '-mm',
      _mmprojPath,
      '--tts-lang',
      _ttsLang,
      '--tts-voice',
      _ttsVoice,
      '-p',
      text,
      '-o',
      outPath,
    ];
    final r = await Process.run(
      _ttsBin!,
      args,
      workingDirectory: File(_ttsBin!).parent.path,
    );
    if (r.exitCode != 0) {
      throw StateError('llama-tts exit ${r.exitCode}: ${r.stderr}');
    }
    final f = File(outPath);
    final bytes = await f.readAsBytes();
    await f.delete().catchError((_) => f);
    return bytes;
  }

  /// ASR LFM3-Omni via llama-mtmd-cli (sous-process isolé).
  Future<String> transcribe(Float32List audio) async {
    final router = _asrRouter;
    if (router != null && router.hasEngine) {
      try {
        return await router.transcribe(
          audio,
          options: AsrOptions(language: _recognitionLang),
        );
      } catch (e) {
        _lastError = e.toString();
        AppLogger.error('[VoiceSidecar] transcribe failed: $e');
        _onError?.call(e.toString());
        return '';
      }
    }
    if (_asrBin == null || !File(_modelPath).existsSync()) {
      final le = 'ASR indisponible (llama-mtmd-cli ou modèle manquant)';
      AppLogger.error('[VoiceSidecar] $le');
      _onError?.call(le);
      return '';
    }
    try {
      final wav = _writeWav(audio, 16000);
      final langName = _langName(_ttsLang);
      final args = <String>[
        '-m',
        _modelPath,
        '-mm',
        _mmprojPath,
        '--audio',
        wav,
        '-sys',
        'Perform ASR in $langName.',
        '-p',
        '<__media__>',
      ];
      final r = await Process.run(
        _asrBin!,
        args,
        workingDirectory: File(_asrBin!).parent.path,
      );
      await File(wav).delete().catchError((_) => File(wav));
      if (r.exitCode != 0) {
        throw StateError('ASR exit ${r.exitCode}: ${r.stderr}');
      }
      final text = (r.stdout as String).trim();
      AppLogger.info(
        '[VoiceSidecar] ASR text: ${text.isEmpty ? '(empty)' : text}',
      );
      return text;
    } catch (e) {
      _lastError = e.toString();
      AppLogger.error('[VoiceSidecar] transcribe failed: $e');
      _onError?.call(e.toString());
      return '';
    }
  }

  String _langName(String code) {
    switch (code) {
      case 'en':
        return 'English';
      case 'es':
        return 'Spanish';
      case 'de':
        return 'German';
      case 'it':
        return 'Italian';
      case 'pt':
        return 'Portuguese';
      case 'ja':
        return 'Japanese';
      case 'zh':
        return 'Chinese';
      default:
        return 'French';
    }
  }

  String _tempPath(String prefix) {
    final d = Directory.systemTemp.path;
    final sep = Platform.pathSeparator;
    final t = DateTime.now().microsecondsSinceEpoch;
    return '$d$sep$prefix$t.wav';
  }

  String _writeWav(Float32List samples, int sampleRate) {
    final path = _tempPath('aura_asr');
    final dataLen = samples.length * 2;
    final header = <int>[
      0x52, 0x49, 0x46, 0x46, // RIFF
      (dataLen + 36) & 0xFF,
      ((dataLen + 36) >> 8) & 0xFF,
      ((dataLen + 36) >> 16) & 0xFF,
      ((dataLen + 36) >> 24) & 0xFF,
      0x57, 0x41, 0x56, 0x45, // WAVE
      0x66, 0x6D, 0x74, 0x20, // "fmt "
      16, 0, 0, 0, // PCM
      1, 0, // PCM
      1, 0, // mono
      sampleRate & 0xFF,
      (sampleRate >> 8) & 0xFF,
      (sampleRate >> 16) & 0xFF,
      (sampleRate >> 24) & 0xFF,
      (sampleRate * 2) & 0xFF,
      ((sampleRate * 2) >> 8) & 0xFF,
      ((sampleRate * 2) >> 16) & 0xFF,
      ((sampleRate * 2) >> 24) & 0xFF,
      2, 0, // block align
      16, 0, // bits
      0x64, 0x61, 0x74, 0x61, // "data"
      dataLen & 0xFF,
      (dataLen >> 8) & 0xFF,
      (dataLen >> 16) & 0xFF,
      (dataLen >> 24) & 0xFF,
    ];
    final pcm = BytesBuilder();
    for (final s in samples) {
      final v = (s.clamp(-1.0, 1.0) * 32767).round();
      pcm.add([v & 0xFF, (v >> 8) & 0xFF]);
    }
    final all = BytesBuilder();
    all.add(header);
    all.add(pcm.takeBytes());
    File(path).writeAsBytesSync(all.toBytes());
    return path;
  }

  static String? _findBin(String modelsDir, List<String> names) {
    final exeDir = File(Platform.resolvedExecutable).parent.path;
    final sep = Platform.pathSeparator;
    // Les DLL (ggml/llama) sont dans llama/cpu ou llama/cuda : les prioriser.
    final dirs = <String>[
      '$exeDir${sep}llama${sep}cpu',
      '$exeDir${sep}llama${sep}cuda',
      '$exeDir${sep}llama',
      modelsDir,
      exeDir,
    ];
    for (final d in dirs) {
      for (final n in names) {
        final f = File('$d$sep$n');
        if (f.existsSync()) return f.path;
      }
    }
    return null;
  }

  Future<void> updateConfig({
    String? whisperModel,
    String? ttsVoice,
    String? ttsLang,
    double? ttsSpeed,
    double? vadThreshold,
    bool? bargeInEnabled,
  }) async {
    if (whisperModel != null) _whisperModel = whisperModel;
    if (ttsVoice != null) _ttsVoice = ttsVoice;
    if (ttsLang != null) _ttsLang = ttsLang;
    if (ttsSpeed != null) _ttsSpeed = ttsSpeed;
    if (vadThreshold != null) _vadThreshold = vadThreshold;
    if (bargeInEnabled != null) _bargeInEnabled = bargeInEnabled;
    if (ttsLang != null) await _tts?.setLanguage(ttsLang);
  }

  Future<void> interrupt() async {
    // 1. Invalider le tour courant (epoch++) et marquer l'état interrompu.
    turns.interrupt();
    state.applyInterrupt();
    _emit(VoiceEventType.responseInterrupt);
    // 2. Arrêter la lecture client et vider la file de lecture.
    _speakGen++;
    _speakPending = 0;
    _ttsSignal?.cancel();
    // 3. Arrêter la génération TTS (blocs audio).
    try {
      await _ttsPlayer?.stop();
    } catch (_) {}
    // 4. Fermer le flux texte sortant (côté client/Core).
    // 5. Annuler la génération Core si active.
    _orch.interrupt();
    if (_flutterTtsUsed) {
      try {
        await _tts?.stop();
      } catch (_) {}
    }
    _speaking = false;
    _listening = _enabled;
    _notifySpeakingChanged(false);
    _notifyListeningChanged(_listening);
    _onInterruption?.call();
    AppLogger.info('[VoiceSidecar] Interrupt requested');
  }

  void _notifyStateChanged() => _onStateChanged?.call();
  void _notifyListeningChanged(bool v) => _onListeningChanged?.call(v);
  void _notifySpeakingChanged(bool v) => _onSpeakingChanged?.call(v);

  void _emit(
    VoiceEventType type, {
    Map<String, dynamic>? data,
    String? taskId,
  }) {
    final ts = DateTime.now().millisecondsSinceEpoch;
    final event = OrchestratorEvent(
      type: type,
      sessionId: turns.sessionId,
      turnId: 0,
      epoch: 0,
      timestamp: ts,
      taskId: taskId,
      data: data,
    );
    bus.emit(turns.stamp(event, timestamp: ts));
  }

  /// Annule le tour courant (sortie + génération) et émet `response.cancelled`.
  void emitCancelled() {
    turns.interrupt();
    state.applyInterrupt();
    _emit(VoiceEventType.responseCancelled);
  }

  Future<void> stop() async {
    _enabled = false;
    _listening = false;
    _speaking = false;
    state.reset();
    _vad.reset();
    _speakGen++;
    _speakPending = 0;
    _speakChain = Future.value();
    _ttsSignal?.cancel();
    if (_captureCompleter != null) {
      _captureCompleter?.complete(null);
      _captureCompleter = null;
    }
    await _micSub?.cancel();
    _micSub = null;
    try {
      await _recorder.stop();
    } catch (_) {}
    if (_pendingTranscriptions.isNotEmpty) {
      await Future.wait(_pendingTranscriptions.toList());
    }
    try {
      await _ttsPlayer?.stop();
    } catch (_) {}
    if (_flutterTtsUsed) {
      try {
        await _tts?.stop();
      } catch (_) {}
    }
    _notifyListeningChanged(false);
    _notifySpeakingChanged(false);
    _notifyStateChanged();
    AppLogger.info('[VoiceSidecar] Stopped');
  }

  Future<void> dispose() async {
    await stop();
    _orchestrator = null;
    AppLogger.info('[VoiceSidecar] Disposed');
  }
}
