import 'dart:async';
import 'dart:convert';

import 'orchestrator_event.dart';
import 'turn_manager.dart';

class EventBus {
  EventBus({this.turnManager, this.rejectStale = true});

  final TurnManager? turnManager;
  final bool rejectStale;

  final _controller = StreamController<OrchestratorEvent>.broadcast();
  final _frameController = StreamController<String>.broadcast();

  Stream<OrchestratorEvent> get stream => _controller.stream;
  Stream<String> get frames => _frameController.stream;

  int _dropped = 0;
  int get droppedCount => _dropped;

  bool get isOpen => !_controller.isClosed;

  void emit(OrchestratorEvent event) {
    if (_controller.isClosed) return;
    if (rejectStale && turnManager != null && turnManager!.isStaleEvent(event)) {
      _dropped++;
      return;
    }
    _controller.add(event);
    if (!_frameController.isClosed) {
      _frameController.add(event.toJsonString());
    }
  }

  void emitFromJson(String frame) {
    final decoded = jsonDecode(frame);
    final event = OrchestratorEvent.fromJson(decoded as Map<String, dynamic>);
    emit(event);
  }

  Future<void> close() async {
    await _controller.close();
    await _frameController.close();
  }
}