enum ConversationState {
  idle,
  listening,
  transcribing,
  thinking,
  delegating,
  responding,
  speaking,
  interrupted,
  error,
}

class ConversationStatus {
  const ConversationStatus({
    this.listening = false,
    this.transcribing = false,
    this.thinking = false,
    this.delegating = false,
    this.responding = false,
    this.speaking = false,
    this.interrupted = false,
    this.error = false,
  });

  final bool listening;
  final bool transcribing;
  final bool thinking;
  final bool delegating;
  final bool responding;
  final bool speaking;
  final bool interrupted;
  final bool error;

  Set<ConversationState> get states {
    final s = <ConversationState>{};
    if (listening) s.add(ConversationState.listening);
    if (transcribing) s.add(ConversationState.transcribing);
    if (thinking) s.add(ConversationState.thinking);
    if (delegating) s.add(ConversationState.delegating);
    if (responding) s.add(ConversationState.responding);
    if (speaking) s.add(ConversationState.speaking);
    if (interrupted) s.add(ConversationState.interrupted);
    if (error) s.add(ConversationState.error);
    if (s.isEmpty) s.add(ConversationState.idle);
    return s;
  }

  bool get isBusy =>
      listening ||
      transcribing ||
      thinking ||
      delegating ||
      responding ||
      speaking;
}

class ConversationStateMachine {
  ConversationStatus _status = const ConversationStatus();

  ConversationStatus get status => _status;

  ConversationStatus set({
    bool? listening,
    bool? transcribing,
    bool? thinking,
    bool? delegating,
    bool? responding,
    bool? speaking,
    bool? interrupted,
    bool? error,
  }) {
    _status = ConversationStatus(
      listening: listening ?? _status.listening,
      transcribing: transcribing ?? _status.transcribing,
      thinking: thinking ?? _status.thinking,
      delegating: delegating ?? _status.delegating,
      responding: responding ?? _status.responding,
      speaking: speaking ?? _status.speaking,
      interrupted: interrupted ?? _status.interrupted,
      error: error ?? _status.error,
    );
    return _status;
  }

  ConversationStatus reset() {
    _status = const ConversationStatus();
    return _status;
  }

  ConversationStatus applyInterrupt() {
    _status = ConversationStatus(
      listening: _status.listening,
      transcribing: false,
      thinking: false,
      delegating: false,
      responding: false,
      speaking: false,
      interrupted: true,
      error: false,
    );
    return _status;
  }

  ConversationStatus clearInterrupt() {
    if (!_status.interrupted) return _status;
    _status = ConversationStatus(
      listening: _status.listening,
      transcribing: _status.transcribing,
      thinking: _status.thinking,
      delegating: _status.delegating,
      responding: _status.responding,
      speaking: _status.speaking,
      interrupted: false,
      error: _status.error,
    );
    return _status;
  }
}