import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

/// Graba un equipo con grabar.py. Ver [FlashDevice].
///
/// En la app distribuida se usa grabar.exe; con flutter run, el script con Python.
Future<String?> flashWithScript({
  required Directory dataDir,
  required String model,
  required int id,
  required String port,
}) async {
  final args = ['--data-dir', dataDir.path, model, '$id', port];
  final exe = p.join(p.dirname(Platform.resolvedExecutable), 'grabar.exe');
  const encoding = Utf8Codec(allowMalformed: true);
  final ProcessResult result;
  try {
    result = File(exe).existsSync()
        ? await Process.run(exe, args, stdoutEncoding: encoding, stderrEncoding: encoding)
        : await Process.run('python', ['./lib/script/grabar.py', ...args],
            stdoutEncoding: encoding, stderrEncoding: encoding);
  } on ProcessException catch (e) {
    return 'No se pudo iniciar el script de grabación: ${e.message}';
  }
  if (result.exitCode == 0) return null;
  final output = '${result.stdout}\n${result.stderr}'.trim();
  return output.isEmpty ? 'El script terminó con el código ${result.exitCode}' : output;
}
