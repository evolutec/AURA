import 'dart:async';

import '../Parametres/Agents/agent_profile.dart';

/// Résultat d'un agent individuel dans une exécution multi-agent.
class AgentResult {
  final String agentId;
  final String agentName;
  final String output;
  final bool ok;
  final String? error;
  final int elapsedMs;

  const AgentResult({
    required this.agentId,
    required this.agentName,
    required this.output,
    required this.ok,
    this.error,
    required this.elapsedMs,
  });
}

/// Orchestrateur multi-agent : exécute plusieurs agents en parallèle sur un
/// même prompt et agrège leurs résultats.
///
/// Permet de comparer les perspectives (Ask, Code, Review) ou de déléguer
/// des sous-tâches spécialisées. L'agrégation est configurable.
class MultiAgentOrchestrator {
  final List<AgentProfile> agents;
  final Future<String> Function(AgentProfile agent, String prompt) runner;

  MultiAgentOrchestrator({
    required this.agents,
    required this.runner,
  });

  /// Exécute tous les agents en parallèle et renvoie leurs résultats.
  Future<List<AgentResult>> runAll(String prompt) async {
    final futures = agents.map((a) async {
      final sw = Stopwatch()..start();
      try {
        final out = await runner(a, prompt);
        sw.stop();
        return AgentResult(
          agentId: a.id,
          agentName: a.name,
          output: out,
          ok: true,
          elapsedMs: sw.elapsedMilliseconds,
        );
      } catch (e) {
        sw.stop();
        return AgentResult(
          agentId: a.id,
          agentName: a.name,
          output: '',
          ok: false,
          error: e.toString(),
          elapsedMs: sw.elapsedMilliseconds,
        );
      }
    });
    return Future.wait(futures);
  }

  /// Agrège les résultats en un seul bloc de texte (par défaut : sections
  /// par agent). Les agents en échec sont signalés.
  String aggregate(List<AgentResult> results, {String separator = '\n\n'}) {
    final buf = StringBuffer();
    for (final r in results) {
      buf.writeln('## ${r.agentName} (${r.agentId})');
      if (r.ok) {
        buf.writeln(r.output.trim());
      } else {
        buf.writeln('Échec: ${r.error}');
      }
      buf.writeln();
    }
    return buf.toString().trim();
  }

  /// Exécute un seul agent par id.
  Future<AgentResult?> runOne(String agentId, String prompt) async {
    final agent = agents.firstWhere(
      (a) => a.id == agentId,
      orElse: () => throw StateError('Agent inconnu: $agentId'),
    );
    final sw = Stopwatch()..start();
    try {
      final out = await runner(agent, prompt);
      sw.stop();
      return AgentResult(
        agentId: agent.id,
        agentName: agent.name,
        output: out,
        ok: true,
        elapsedMs: sw.elapsedMilliseconds,
      );
    } catch (e) {
      sw.stop();
      return AgentResult(
        agentId: agent.id,
        agentName: agent.name,
        output: '',
        ok: false,
        error: e.toString(),
        elapsedMs: sw.elapsedMilliseconds,
      );
    }
  }
}