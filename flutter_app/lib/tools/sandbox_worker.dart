import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Worker sandbox isolé : s'exécute dans un processus séparé du Flutter.
///
/// Protocole stdin/stdout (JSON par ligne) :
///   Entrée  : {"code":"...","runtime":"python","timeout_s":30,"workdir":"..."}
///   Sortie  : {"ok":true,"output":"...","exit":0}
///
/// Le worker :
///   - travaille dans un répertoire éphémère fourni par le parent ;
///   - n'hérite d'aucune variable d'environnement sensible (env nettoyé) ;
///   - n'a pas d'accès réseau (le parent peut couper via flags) ;
///   - est tué avec tous ses descendants à l'expiration.
Future<void> main(List<String> args) async {
  var pending = 0;
  var closed = false;
  final done = Completer<void>();
  void checkDone() {
    if (closed && pending == 0 && !done.isCompleted) done.complete();
  }

  stdin
      .transform(utf8.decoder)
      .transform(const LineSplitter())
      .listen((line) async {
    if (line.trim().isEmpty) return;
    pending++;
    Map<String, dynamic> req;
    try {
      req = jsonDecode(line) as Map<String, dynamic>;
    } catch (e) {
      _emit({'ok': false, 'output': 'Requête invalide: $e', 'exit': 2});
      pending--;
      checkDone();
      return;
    }
    final result = await _run(req);
    _emit(result);
    exitCode = result['ok'] == true ? 0 : 1;
    pending--;
    checkDone();
  }, onDone: () {
    closed = true;
    checkDone();
  });

  await done.future;
}

void _emit(Map<String, dynamic> data) {
  stdout.writeln(jsonEncode(data));
}

Future<Map<String, dynamic>> _run(Map<String, dynamic> req) async {
  final code = req['code']?.toString() ?? '';
  final runtime = (req['runtime']?.toString() ?? 'python').toLowerCase().trim();
  final timeoutS = (req['timeout_s'] as int?) ?? 30;
  final workdir = req['workdir']?.toString() ?? '';
  // Réseau coupé par défaut ; plafond de sortie pour éviter les débordements.
  final network = req['network'] == true;
  final maxOutput = (req['max_output'] as int?) ?? 8000;
  // Quotas best-effort (POSIX via ulimit) ; 0 = désactivé.
  final maxMemMb = (req['max_memory_mb'] as int?) ?? 0;
  final maxCpuS = (req['max_cpu_s'] as int?) ?? 0;

  if (code.trim().isEmpty) {
    return {'ok': false, 'output': 'Code vide', 'exit': 2};
  }

  Directory? work;
  try {
    work = workdir.isNotEmpty
        ? Directory(workdir)
        : await Directory.systemTemp.createTemp('aura_sbx_');
    if (!await work.exists()) await work.create(recursive: true);
  } catch (e) {
    return {'ok': false, 'output': 'Workspace indisponible: $e', 'exit': 2};
  }

  String ext;
  List<List<String>> candidates;
  switch (runtime) {
    case 'javascript':
    case 'js':
    case 'node':
    case 'nodejs':
      ext = 'js';
      candidates = [
        ['node', 'PLACEHOLDER'],
      ];
      break;
    case 'bun':
      ext = 'js';
      candidates = [
        ['bun', 'run', 'PLACEHOLDER'],
        ['node', 'PLACEHOLDER'],
      ];
      break;
    case 'rust':
    case 'rustc':
      ext = 'rs';
      candidates = [
        ['rustc', 'PLACEHOLDER', '-o', 'PLACEHOLDER_BIN', '-A', 'warnings'],
      ];
      break;
    case 'tsc':
    case 'typescript':
    case 'ts':
      ext = 'ts';
      candidates = [
        ['tsc', 'PLACEHOLDER', '--outDir', '.'],
      ];
      break;
    case 'python':
    case 'py':
    default:
      ext = 'py';
      candidates = [
        ['py', '-3', 'PLACEHOLDER'],
        ['python', 'PLACEHOLDER'],
        ['python3', 'PLACEHOLDER'],
      ];
  }

  final filePath = '${work.path}${Platform.pathSeparator}main.$ext';
  final file = File(filePath);
  try {
    await file.writeAsString(code);
  } catch (e) {
    _cleanup(work);
    return {'ok': false, 'output': 'Écriture code impossible: $e', 'exit': 2};
  }

  final binPath =
      '${work.path}${Platform.pathSeparator}main${Platform.isWindows ? '.exe' : ''}';
  final realCandidates = candidates
      .map((c) => c
          .map((s) => s == 'PLACEHOLDER'
              ? filePath
              : (s == 'PLACEHOLDER_BIN' ? binPath : s))
          .toList())
      .toList();

  // Compile puis exécution pour Rust/TypeScript (compilation dans le worker).
  List<List<String>> runCandidates = realCandidates;
  if (runtime == 'rust' || runtime == 'rustc') {
    final comp = await Process.run(
      realCandidates.first.first,
      realCandidates.first.sublist(1),
      workingDirectory: work.path,
      environment: _cleanEnv(network: network),
    );
    if (comp.exitCode != 0) {
      _cleanup(work);
      return {
        'ok': false,
        'output': 'Compilation Rust échouée:\n${comp.stderr}',
        'exit': comp.exitCode,
      };
    }
    runCandidates = [
      [binPath],
    ];
  } else if (runtime == 'tsc' || runtime == 'typescript' || runtime == 'ts') {
    final jsPath = '${work.path}${Platform.pathSeparator}main.js';
    final comp = await Process.run(
      realCandidates.first.first,
      realCandidates.first.sublist(1),
      workingDirectory: work.path,
      environment: _cleanEnv(network: network),
    );
    if (comp.exitCode != 0) {
      _cleanup(work);
      return {
        'ok': false,
        'output': 'Compilation TypeScript échouée:\n${comp.stderr}',
        'exit': comp.exitCode,
      };
    }
    runCandidates = [
      ['node', jsPath],
    ];
  }

  Object? lastErr;
  for (final c in runCandidates) {
    Process? proc;
    try {
      final spawn = _buildSpawn(
        c,
        work.path,
        network: network,
        maxMemMb: maxMemMb,
        maxCpuS: maxCpuS,
      );
      final started = await Process.start(
        spawn.executable,
        spawn.args,
        runInShell: spawn.runInShell,
        mode: ProcessStartMode.normal,
        environment: _cleanEnv(network: network),
        workingDirectory: work.path,
      );
      proc = started;
      final out = StringBuffer();
      final err = StringBuffer();
      started.stdout.transform(utf8.decoder).listen(out.write);
      started.stderr.transform(utf8.decoder).listen(err.write);
      final codeExit = await started.exitCode.timeout(
        Duration(seconds: timeoutS),
        onTimeout: () {
          _killTree(started);
          return -1;
        },
      );
      final text = out.toString().trim();
      final e = err.toString().trim();
      final truncated =
          text.length > maxOutput ? text.substring(0, maxOutput) + '…' : text;
      final ok = codeExit == 0;
      _cleanup(work);
      return {
        'ok': ok,
        'output': ok
            ? (truncated.isEmpty ? '(aucune sortie)' : truncated)
            : (e.isNotEmpty ? e : 'exit $codeExit'),
        'exit': codeExit,
      };
    } catch (e) {
      lastErr = e;
      try {
        _killTree(proc);
      } catch (_) {}
      continue;
    }
  }
  _cleanup(work);
  return {
    'ok': false,
    'output': 'Exécutable absent ou échec: ${lastErr ?? 'introuvable'}',
    'exit': 127,
  };
}

/// Construit la commande de lancement de l'interpréteur.
///
/// L'environnement nettoyé (voir `_cleanEnv`) écrase toute variable sensible
/// en la passant à vide : Dart fusionne l'environnement fourni avec celui du
/// parent, donc une valeur vide annule la valeur héritée.
({String executable, List<String> args, bool runInShell}) _buildSpawn(
  List<String> candidate,
  String workdir, {
  bool network = false,
  int maxMemMb = 0,
  int maxCpuS = 0,
}) {
  var cmd = List<String>.of(candidate);
  // Quotas POSIX : ulimit -v (mémoire, Ko) et -t (temps CPU, s).
  if (!Platform.isWindows && (maxMemMb > 0 || maxCpuS > 0)) {
    final sb = StringBuffer();
    if (maxMemMb > 0) sb.write('ulimit -v ${maxMemMb * 1024}; ');
    if (maxCpuS > 0) sb.write('ulimit -t $maxCpuS; ');
    sb.write(r'exec "$@";');
    cmd = ['sh', '-c', sb.toString(), 'sh', ...cmd];
  }
  // Linux : isole le réseau via un namespace (best-effort, nécessite les droits).
  if (!network && Platform.isLinux) {
    cmd = ['unshare', '-n', '--', ...cmd];
  }
  return (
    executable: cmd.first,
    args: cmd.sublist(1),
    runInShell: false,
  );
}

/// Environnement nettoyé : aucune clé / variable sensible transmise.
///
/// Les variables autorisées conservent leur valeur ; toutes les autres
/// variables de l'environnement courant sont explicitement vidées (leur
/// héritage est ainsi annulé malgré la fusion opérée par Dart sur Windows).
Map<String, String> _cleanEnv({bool network = false}) {
  final env = <String, String>{};
  if (Platform.isWindows) {
    env['SystemRoot'] = Platform.environment['SystemRoot'] ?? r'C:\Windows';
    env['windir'] = Platform.environment['windir'] ?? r'C:\Windows';
    env['TEMP'] = Platform.environment['TEMP'] ?? '';
    env['TMP'] = Platform.environment['TMP'] ?? '';
    env['PATH'] = Platform.environment['PATH'] ?? '';
    env['PATHEXT'] = Platform.environment['PATHEXT'] ?? '.EXE';
  } else {
    env['PATH'] = Platform.environment['PATH'] ?? '/usr/bin:/bin';
    env['HOME'] = Platform.environment['HOME'] ?? '/tmp';
    env['TMPDIR'] = Platform.environment['TMPDIR'] ?? '/tmp';
    env['LANG'] = 'C.UTF-8';
  }
  // Réseau coupé : pointe les proxys vers une adresse morte (best-effort).
  if (!network) {
    env['HTTP_PROXY'] = 'http://127.0.0.1:9';
    env['HTTPS_PROXY'] = 'http://127.0.0.1:9';
    env['http_proxy'] = 'http://127.0.0.1:9';
    env['https_proxy'] = 'http://127.0.0.1:9';
    env['NO_PROXY'] = '';
    env['no_proxy'] = '';
  }
  final allowed = env.keys.toSet();
  for (final k in Platform.environment.keys) {
    if (!allowed.contains(k)) env[k] = '';
  }
  return env;
}

/// Tue un processus et tous ses descendants.
///
/// - Windows : `taskkill /T` parcourt l'arbre des processus.
/// - POSIX : `pkill -P` tue les enfants directs, puis SIGKILL sur le processus.
Future<void> _killTree(Process? p) async {
  if (p == null) return;
  try {
    if (Platform.isWindows) {
      await Process.run('taskkill', ['/PID', '${p.pid}', '/T', '/F']);
    } else {
      try {
        await Process.run('pkill', ['-TERM', '-P', '${p.pid}']);
      } catch (_) {}
      p.kill(ProcessSignal.sigkill);
    }
  } catch (_) {
    try {
      p.kill(ProcessSignal.sigkill);
    } catch (_) {}
  }
}

void _cleanup(Directory work) {
  try {
    if (work.existsSync()) work.deleteSync(recursive: true);
  } catch (_) {}
}