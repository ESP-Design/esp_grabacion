import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

/// Firmware descargado en esta PC y la versión de cada modelo.
class FirmwareStore {
  FirmwareStore(this.dir);

  /// %LOCALAPPDATA%\esp_grabacion
  factory FirmwareStore.local() {
    final appData = Platform.environment['LOCALAPPDATA'];
    if (appData == null) {
      throw StateError('LOCALAPPDATA no está definida');
    }
    return FirmwareStore(Directory(p.join(appData, 'esp_grabacion')));
  }

  static const unknownVersion = 'desconocida';

  final Directory dir;

  File get _versionsFile => File(p.join(dir.path, 'firmware_versions.json'));

  File _firmware(String model) => File(p.join(dir.path, model, 'firmware.bin'));

  /// Versión del firmware que hay en esta PC, o null si no hay.
  ///
  /// Es [unknownVersion] si el archivo no es el que se guardó con esa versión: por un
  /// guardado interrumpido, o porque alguien lo copió a mano.
  String? installedVersion(String model) {
    final file = _firmware(model);
    if (!file.existsSync()) return null;
    if (_readVersions()[model] case {'version': String version, 'sha256': String hash}
        when hash == _hash(file.readAsBytesSync())) {
      return version;
    }
    return unknownVersion;
  }

  /// Guarda un firmware ya verificado; nunca deja un archivo a medio escribir.
  Future<void> save(String model, String version, List<int> bytes) async {
    await _replace(_firmware(model), bytes);
    final versions = _readVersions()..[model] = {'version': version, 'sha256': _hash(bytes)};
    await _replace(
      _versionsFile,
      utf8.encode(const JsonEncoder.withIndent('  ').convert(versions)),
    );
  }

  Map<String, dynamic> _readVersions() {
    try {
      return jsonDecode(_versionsFile.readAsStringSync()) as Map<String, dynamic>;
    } catch (_) {
      // Si falta o está dañado, se vuelve a descargar todo.
      return {};
    }
  }

  static String _hash(List<int> bytes) => sha256.convert(bytes).toString();

  Future<void> _replace(File target, List<int> bytes) async {
    await target.parent.create(recursive: true);
    final partial = File('${target.path}.part');
    await partial.writeAsBytes(bytes, flush: true);
    await partial.rename(target.path);
  }
}
