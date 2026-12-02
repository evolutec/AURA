import '../security/permission_policy.dart';
import 'tool_runner.dart';

class NativeToolDispatcher {
  final PermissionPolicy policy;
  final Future<bool> Function(String name) isEnabled;
  final Future<bool> Function(String name, Map<String, String> args) approve;
  final Future<ToolResult> Function(String name, Map<String, dynamic> args)
  execute;
  final bool Function() isCancelled;

  const NativeToolDispatcher({
    required this.policy,
    required this.isEnabled,
    required this.approve,
    required this.execute,
    required this.isCancelled,
  });

  Future<ToolResult> dispatch(String name, Map<String, dynamic> args) async {
    if (isCancelled()) return const ToolResult(false, 'Action annulée');
    if (!await isEnabled(name)) {
      return ToolResult(false, 'Outil non activé ou indisponible : $name');
    }
    if (isCancelled()) return const ToolResult(false, 'Action annulée');
    final error = ToolRunner.validateToolArgs(name, args);
    if (error != null) return ToolResult(false, error);
    final stringArgs = args.map(
      (key, value) => MapEntry(key, value.toString()),
    );
    final verdict = policy.evaluate(name, stringArgs);
    if (!verdict.allowed) {
      return ToolResult(false, verdict.reason ?? 'Outil interdit');
    }
    if (verdict.needsConfirmation && !await approve(name, stringArgs)) {
      return const ToolResult(false, 'Action refusée par l’utilisateur');
    }
    if (isCancelled()) return const ToolResult(false, 'Action annulée');
    if (!await isEnabled(name)) {
      return ToolResult(false, 'Outil non activé ou indisponible : $name');
    }
    if (isCancelled()) return const ToolResult(false, 'Action annulée');
    return execute(name, args);
  }
}
