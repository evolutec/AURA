import 'dart:convert';

enum VoiceEventType {
  audioInput,
  vadSpeechStarted,
  vadSpeechEnded,
  asrPartial,
  asrFinal,
  conversationInput,
  coreResponseStarted,
  coreTextDelta,
  agentTaskCreated,
  agentTaskProgress,
  agentTaskCompleted,
  agentTaskCancelled,
  ttsRequest,
  ttsAudioChunk,
  bargeIn,
  responseInterrupt,
  responseCancelled,
  responseCompleted,
}

extension VoiceEventTypeWire on VoiceEventType {
  String get wire {
    switch (this) {
      case VoiceEventType.audioInput:
        return 'audio.input';
      case VoiceEventType.vadSpeechStarted:
        return 'vad.speech_started';
      case VoiceEventType.vadSpeechEnded:
        return 'vad.speech_ended';
      case VoiceEventType.asrPartial:
        return 'asr.partial';
      case VoiceEventType.asrFinal:
        return 'asr.final';
      case VoiceEventType.conversationInput:
        return 'conversation.input';
      case VoiceEventType.coreResponseStarted:
        return 'core.response.started';
      case VoiceEventType.coreTextDelta:
        return 'core.text.delta';
      case VoiceEventType.agentTaskCreated:
        return 'agent.task.created';
      case VoiceEventType.agentTaskProgress:
        return 'agent.task.progress';
      case VoiceEventType.agentTaskCompleted:
        return 'agent.task.completed';
      case VoiceEventType.agentTaskCancelled:
        return 'agent.task.cancelled';
      case VoiceEventType.ttsRequest:
        return 'tts.request';
      case VoiceEventType.ttsAudioChunk:
        return 'tts.audio.chunk';
      case VoiceEventType.bargeIn:
        return 'barge.in';
      case VoiceEventType.responseInterrupt:
        return 'response.interrupt';
      case VoiceEventType.responseCancelled:
        return 'response.cancelled';
      case VoiceEventType.responseCompleted:
        return 'response.completed';
    }
  }

  static VoiceEventType? parse(String wire) {
    for (final t in VoiceEventType.values) {
      if (t.wire == wire) return t;
    }
    return null;
  }

  bool get isTaskEvent =>
      this == VoiceEventType.agentTaskCreated ||
      this == VoiceEventType.agentTaskProgress ||
      this == VoiceEventType.agentTaskCompleted ||
      this == VoiceEventType.agentTaskCancelled;

  bool get isControlEvent =>
      this == VoiceEventType.responseInterrupt ||
      this == VoiceEventType.responseCancelled;
}

class OrchestratorEvent {
  OrchestratorEvent({
    required this.type,
    required this.sessionId,
    required this.turnId,
    required this.epoch,
    required this.timestamp,
    this.eventId = '',
    this.taskId,
    Map<String, dynamic>? data,
  }) : data = data ?? <String, dynamic>{};

  final VoiceEventType type;
  final String sessionId;
  final int turnId;
  final int epoch;
  final int timestamp;
  final String eventId;
  final String? taskId;
  final Map<String, dynamic> data;

  bool get isTaskEvent => type.isTaskEvent;
  bool get isControlEvent => type.isControlEvent;

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{
      'type': type.wire,
      'session_id': sessionId,
      'turn_id': turnId,
      'epoch': epoch,
      'timestamp': timestamp,
      'event_id': eventId,
      'data': data,
    };
    if (taskId != null) json['task_id'] = taskId;
    return json;
  }

  String toJsonString() => jsonEncode(toJson());

  factory OrchestratorEvent.fromJson(Map<String, dynamic> json) {
    final rawType = json['type']?.toString() ?? '';
    final type = VoiceEventTypeWire.parse(rawType);
    if (type == null) {
      throw FormatException('Unknown voice event type: $rawType');
    }
    final rawData = json['data'];
    return OrchestratorEvent(
      type: type,
      sessionId: json['session_id']?.toString() ?? '',
      turnId: _asInt(json['turn_id']),
      epoch: _asInt(json['epoch']),
      timestamp: _asInt(json['timestamp']),
      eventId: json['event_id']?.toString() ?? '',
      taskId: json['task_id']?.toString(),
      data: rawData is Map
          ? Map<String, dynamic>.from(rawData)
          : <String, dynamic>{},
    );
  }

  static int _asInt(dynamic v) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse(v?.toString() ?? '') ?? 0;
  }
}