import 'dart:async';
import 'dart:collection';
import 'dart:math';

import '../../logger.dart';

class LlmSignal {
  bool _cancelled = false;
  bool get cancelled => _cancelled;
  void cancel() => _cancelled = true;
}

typedef AgentExecutor = Future<String> Function(
  String agent,
  String input, {
  AgentSpec? spec,
  String? context,
  LlmSignal? signal,
});

enum AgentTaskStatus { pending, running, completed, cancelled, failed }

class AgentSpec {
  const AgentSpec({
    required this.name,
    this.capabilities = const [],
    this.model,
    this.endpoint,
  });

  final String name;
  final List<String> capabilities;
  final String? model;
  final String? endpoint;
}

class AgentTask {
  AgentTask({
    required this.id,
    required this.agent,
    required this.input,
    this.context,
  });

  final String id;
  final String agent;
  final String input;
  final String? context;
  AgentTaskStatus status = AgentTaskStatus.pending;
  String? result;
  String? error;
  final LlmSignal signal = LlmSignal();
}

/// Registre d'agents + exécution parallèle/séquentielle avec annulation.
class AgentManager {
  AgentManager({
    required this.executor,
    this.maxConcurrency = 4,
    this.maxRetries = 0,
    this.retryDelay = Duration.zero,
    this.onTask,
  });

  final AgentExecutor executor;
  final int maxConcurrency;
  final int maxRetries;
  final Duration retryDelay;
  final void Function(AgentTask task)? onTask;

  final Map<String, AgentSpec> _registry = {};
  final Map<String, AgentTask> _tasks = {};
  int _seq = 0;

  void register(AgentSpec spec) => _registry[spec.name] = spec;

  AgentSpec? getAgent(String name) => _registry[name];

  List<String> get agentNames => _registry.keys.toList(growable: false);

  AgentTask? getTask(String id) => _tasks[id];

  AgentTask createTask(String agent, String input, {String? context}) {
    final t = AgentTask(
      id: 'task_${_seq++}',
      agent: agent,
      input: input,
      context: context,
    );
    _tasks[t.id] = t;
    _notify(t);
    return t;
  }

  Future<void> cancelTask(String id) async {
    final t = _tasks[id];
    if (t == null) return;
    t.signal.cancel();
    if (t.status == AgentTaskStatus.pending ||
        t.status == AgentTaskStatus.running) {
      t.status = AgentTaskStatus.cancelled;
      _notify(t);
    }
  }

  Future<void> cancelAll() async {
    for (final id in _tasks.keys.toList()) {
      await cancelTask(id);
    }
  }

  Future<AgentTask> _run(AgentTask t) async {
    if (t.signal.cancelled) {
      t.status = AgentTaskStatus.cancelled;
      _notify(t);
      return t;
    }
    t.status = AgentTaskStatus.running;
    _notify(t);
    final spec = _registry[t.agent];
    for (var attempt = 0; attempt <= maxRetries; attempt++) {
      try {
        final out = await executor(
          t.agent,
          t.input,
          spec: spec,
          context: t.context,
          signal: t.signal,
        );
        if (t.signal.cancelled) {
          t.status = AgentTaskStatus.cancelled;
        } else {
          t.result = out;
          t.status = AgentTaskStatus.completed;
        }
        _notify(t);
        return t;
      } catch (e) {
        if (t.signal.cancelled) {
          t.status = AgentTaskStatus.cancelled;
          _notify(t);
          return t;
        }
        if (attempt >= maxRetries) {
          t.error = e.toString();
          t.status = AgentTaskStatus.failed;
          AppLogger.error(
            '[AgentManager] task ${t.id} failed after ${attempt + 1} attempt(s): $e',
          );
          _notify(t);
          return t;
        }
        if (retryDelay > Duration.zero) {
          await Future.delayed(retryDelay);
        }
      }
    }
    return t;
  }

  Future<List<AgentTask>> runSequential(List<AgentTask> tasks) async {
    final out = <AgentTask>[];
    for (final t in tasks) {
      if (t.signal.cancelled) {
        t.status = AgentTaskStatus.cancelled;
        _notify(t);
        out.add(t);
        continue;
      }
      out.add(await _run(t));
    }
    return out;
  }

  Future<List<AgentTask>> runParallel(List<AgentTask> tasks) async {
    final results = <AgentTask>[];
    if (tasks.isEmpty) return results;
    final queue = Queue<AgentTask>.from(tasks);
    Future<void> worker() async {
      while (queue.isNotEmpty) {
        final t = queue.removeFirst();
        if (t.signal.cancelled) {
          t.status = AgentTaskStatus.cancelled;
          _notify(t);
          results.add(t);
          continue;
        }
        results.add(await _run(t));
      }
    }

    final n = max(1, min(maxConcurrency, tasks.length));
    await Future.wait([for (var i = 0; i < n; i++) worker()]);
    return results;
  }

  void _notify(AgentTask t) => onTask?.call(t);
}