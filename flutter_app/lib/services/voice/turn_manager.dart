import 'orchestrator_event.dart';

class TurnContext {
  TurnContext({required this.turnId, required this.epoch});

  final int turnId;
  final int epoch;
}

class TurnManager {
  TurnManager({this.sessionId = 'default'});

  final String sessionId;
  int _epoch = 0;
  int _turnId = 0;
  TurnContext? _current;

  int get epoch => _epoch;
  int get turnId => _turnId;
  TurnContext? get current => _current;

  TurnContext beginTurn() {
    _turnId += 1;
    _current = TurnContext(turnId: _turnId, epoch: _epoch);
    return _current!;
  }

  TurnContext interrupt() {
    _epoch += 1;
    _current = null;
    return TurnContext(turnId: _turnId, epoch: _epoch);
  }

  bool isStale({int? turnId, int? epoch}) {
    if (epoch != null && epoch != _epoch) return true;
    if (turnId != null && turnId != _turnId) return true;
    return false;
  }

  bool isStaleEvent(OrchestratorEvent event) {
    if (event.isControlEvent) return false;
    return isStale(turnId: event.turnId, epoch: event.epoch);
  }

  OrchestratorEvent stamp(
    OrchestratorEvent event, {
    int? timestamp,
    String? eventId,
  }) {
    final ctx = _current ?? TurnContext(turnId: _turnId, epoch: _epoch);
    return OrchestratorEvent(
      type: event.type,
      sessionId: event.sessionId.isEmpty ? sessionId : event.sessionId,
      turnId: ctx.turnId,
      epoch: ctx.epoch,
      timestamp: timestamp ?? event.timestamp,
      eventId: eventId ?? event.eventId,
      taskId: event.taskId,
      data: event.data,
    );
  }
}