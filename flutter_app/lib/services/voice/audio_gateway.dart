enum VadPhase { idle, speech }

class VadConfig {
  const VadConfig({
    this.threshold = 0.035,
    this.silenceChunks = 12,
    this.minPeak = 0.013,
  });

  final double threshold;
  final int silenceChunks;
  final double minPeak;
}

class VadEvent {
  const VadEvent(this.started, {this.peak = 0});

  final bool started;
  final double peak;
}

/// Cœur de l'Audio Gateway : machine à états VAD pure ( testable ).
///
/// `process(rms)` renvoie un `VadEvent` à chaque transition (début/fin de
/// parole), sinon `null`. La détection de barge-in (parler pendant que le TTS
/// parle) est gérée par l'appelant à partir de `started`.
class VadGate {
  VadGate({VadConfig config = const VadConfig()}) : _c = config;

  VadConfig _c;
  VadPhase phase = VadPhase.idle;
  int _silence = 0;
  double _peak = 0;

  void configure(VadConfig config) => _c = config;

  VadEvent? process(double rms) {
    if (phase == VadPhase.idle) {
      if (rms > _c.threshold) {
        phase = VadPhase.speech;
        _silence = 0;
        _peak = rms;
        return const VadEvent(true);
      }
      return null;
    }
    if (rms > _c.threshold) {
      _silence = 0;
      if (rms > _peak) _peak = rms;
      return null;
    }
    _silence++;
    if (_silence >= _c.silenceChunks) {
      final peak = _peak;
      phase = VadPhase.idle;
      _silence = 0;
      _peak = 0;
      return VadEvent(false, peak: peak);
    }
    return null;
  }

  void reset() {
    phase = VadPhase.idle;
    _silence = 0;
    _peak = 0;
  }
}